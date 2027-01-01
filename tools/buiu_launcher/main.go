package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"time"
)

type LauncherConfig struct {
	Repo           string `json:"repo"`
	APIBase        string `json:"api_base,omitempty"`
	RawBase        string `json:"raw_base,omitempty"`
	AutoUpdate     bool   `json:"auto_update"`
	GameExecutable string `json:"game_executable,omitempty"`
}

type LocalVersion struct {
	Version   string `json:"version"`
	UpdatedAt string `json:"updated_at,omitempty"`
}

type GHAsset struct {
	Name               string `json:"name"`
	BrowserDownloadURL string `json:"browser_download_url"`
	Size               int64  `json:"size"`
}

type GHRelease struct {
	TagName string    `json:"tag_name"`
	Name    string    `json:"name"`
	Body    string    `json:"body"`
	Assets  []GHAsset `json:"assets"`
}

type PatchFileEntry struct {
	AssetName  string `json:"asset_name"`
	TargetPath string `json:"target_path"`
	SHA256     string `json:"sha256"`
}

type UpdateManifest struct {
	Version string           `json:"version"`
	Notes   string           `json:"notes,omitempty"`
	Files   []PatchFileEntry `json:"files"`
}

func normalizeVersion(v string) string {
	return strings.TrimSpace(strings.TrimPrefix(strings.TrimPrefix(v, "v"), "V"))
}

func isNewerVersion(remote, local string) bool {
	rParts := strings.Split(normalizeVersion(remote), ".")
	lParts := strings.Split(normalizeVersion(local), ".")
	maxLen := len(rParts)
	if len(lParts) > maxLen {
		maxLen = len(lParts)
	}
	for i := 0; i < maxLen; i++ {
		var rv, lv int
		if i < len(rParts) {
			rv, _ = strconv.Atoi(strings.SplitN(rParts[i], "-", 2)[0])
		}
		if i < len(lParts) {
			lv, _ = strconv.Atoi(strings.SplitN(lParts[i], "-", 2)[0])
		}
		if rv > lv {
			return true
		}
		if rv < lv {
			return false
		}
	}
	return false
}

func fileSHA256(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return "", err
	}
	return hex.EncodeToString(h.Sum(nil)), nil
}

func downloadWithVerify(client *http.Client, url, destPath, expectedSHA string) error {
	if expectedSHA != "" {
		if existing, err := fileSHA256(destPath); err == nil && strings.EqualFold(existing, expectedSHA) {
			return nil // Já está idêntico no disco!
		}
	}

	if err := os.MkdirAll(filepath.Dir(destPath), 0o755); err != nil {
		return err
	}

	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return err
	}
	req.Header.Set("User-Agent", "ShowDoBuiu-Launcher/3.0")
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("download HTTP %d (%s)", resp.StatusCode, url)
	}

	tmpPath := destPath + ".tmp"
	out, err := os.Create(tmpPath)
	if err != nil {
		return err
	}
	h := sha256.New()
	_, copyErr := io.Copy(io.MultiWriter(out, h), resp.Body)
	closeErr := out.Close()
	if copyErr != nil {
		_ = os.Remove(tmpPath)
		return copyErr
	}
	if closeErr != nil {
		_ = os.Remove(tmpPath)
		return closeErr
	}

	gotSHA := hex.EncodeToString(h.Sum(nil))
	if expectedSHA != "" && !strings.EqualFold(gotSHA, expectedSHA) {
		_ = os.Remove(tmpPath)
		return fmt.Errorf("SHA-256 inválido para %s (esperado %s, recebido %s)", filepath.Base(destPath), expectedSHA, gotSHA)
	}

	oldPath := destPath + ".old"
	_ = os.Remove(oldPath)
	if _, err := os.Stat(destPath); err == nil {
		_ = os.Rename(destPath, oldPath)
	}
	if err := os.Rename(tmpPath, destPath); err != nil {
		_ = os.Rename(oldPath, destPath)
		_ = os.Remove(tmpPath)
		return err
	}
	_ = os.Remove(oldPath)
	return nil
}

func safeTargetPath(baseDir, rel string) (string, error) {
	cleaned := filepath.Clean(rel)
	if filepath.IsAbs(cleaned) || strings.HasPrefix(cleaned, "..") {
		return "", fmt.Errorf("caminho inválido no manifest: %s", rel)
	}
	full := filepath.Join(baseDir, cleaned)
	absBase, _ := filepath.Abs(baseDir)
	absFull, _ := filepath.Abs(full)
	if !strings.HasPrefix(absFull, absBase+string(os.PathSeparator)) && absFull != absBase {
		return "", fmt.Errorf("caminho fora da pasta do jogo: %s", rel)
	}
	return full, nil
}

func fetchManifestJSON(client *http.Client, url string) (UpdateManifest, error) {
	var manifest UpdateManifest
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return manifest, err
	}
	req.Header.Set("User-Agent", "ShowDoBuiu-Launcher/3.0")
	resp, err := client.Do(req)
	if err != nil {
		return manifest, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return manifest, fmt.Errorf("manifest HTTP %d (%s)", resp.StatusCode, url)
	}
	if err := json.NewDecoder(resp.Body).Decode(&manifest); err != nil {
		return manifest, err
	}
	return manifest, nil
}

func checkAndApplyUpdate(baseDir string, cfg LauncherConfig, interactive bool) (updated bool, newVersion string, err error) {
	if strings.TrimSpace(cfg.Repo) == "" {
		return false, "", nil
	}

	localVer := LocalVersion{Version: "0.0.0"}
	if raw, rerr := os.ReadFile(filepath.Join(baseDir, "version.json")); rerr == nil {
		_ = json.Unmarshal(raw, &localVer)
	}

	apiBase := cfg.APIBase
	if apiBase == "" {
		apiBase = "https://api.github.com"
	}
	rawBase := cfg.RawBase
	if rawBase == "" {
		rawBase = "https://raw.githubusercontent.com"
	}
	rawUpdatesBase := fmt.Sprintf("%s/%s/updates", strings.TrimRight(rawBase, "/"), cfg.Repo)

	metaClient := &http.Client{Timeout: 6 * time.Second}
	// O pacote tem uns 50 MB: internet lenta precisa de mais que 1 minuto e meio
	dlClient := &http.Client{Timeout: 15 * time.Minute}

	var remoteVer string
	var manifest UpdateManifest
	assetURLs := map[string]string{}

	// Canal 1: GitHub Releases API (se houver manifest anexado na Release)
	apiURL := fmt.Sprintf("%s/repos/%s/releases/latest", strings.TrimRight(apiBase, "/"), cfg.Repo)
	if req, rerr := http.NewRequest("GET", apiURL, nil); rerr == nil {
		req.Header.Set("Accept", "application/vnd.github+json")
		req.Header.Set("User-Agent", "ShowDoBuiu-Launcher/3.0")
		if resp, derr := metaClient.Do(req); derr == nil {
			defer resp.Body.Close()
			if resp.StatusCode == http.StatusOK {
				var rel GHRelease
				if json.NewDecoder(resp.Body).Decode(&rel) == nil {
					for _, a := range rel.Assets {
						assetURLs[a.Name] = a.BrowserDownloadURL
					}
					if mURL, ok := assetURLs["update_manifest.json"]; ok {
						if m, merr := fetchManifestJSON(dlClient, mURL); merr == nil {
							manifest = m
							remoteVer = normalizeVersion(rel.TagName)
						}
					}
				}
			}
		}
	}

	// Canal 2: Branch oficial "updates" do repositório GitHub (patches leves via git push!)
	if len(manifest.Files) == 0 {
		m, merr := fetchManifestJSON(metaClient, rawUpdatesBase+"/update_manifest.json")
		if merr != nil {
			return false, localVer.Version, merr
		}
		manifest = m
		remoteVer = normalizeVersion(m.Version)
		for _, entry := range manifest.Files {
			if _, exists := assetURLs[entry.AssetName]; !exists {
				assetURLs[entry.AssetName] = rawUpdatesBase + "/" + entry.AssetName
			}
		}
	}

	if remoteVer == "" || !isNewerVersion(remoteVer, localVer.Version) {
		return false, localVer.Version, nil
	}

	if interactive && !cfg.AutoUpdate {
		msg := fmt.Sprintf(
			"Uma nova atualização do SHOW DO BUIU 3D está disponível!\n\nVersão atual: v%s\nNova versão: v%s\n\nDeseja atualizar agora antes de abrir o jogo?",
			normalizeVersion(localVer.Version), remoteVer,
		)
		if !askYesNo("Atualização disponível — SHOW DO BUIU 3D", msg) {
			return false, localVer.Version, nil
		}
	}

	// Aplica cada arquivo do patch com validação SHA-256
	for _, entry := range manifest.Files {
		dlURL, ok := assetURLs[entry.AssetName]
		if !ok {
			return false, localVer.Version, fmt.Errorf("asset %s não encontrado", entry.AssetName)
		}
		destPath, serr := safeTargetPath(baseDir, entry.TargetPath)
		if serr != nil {
			return false, localVer.Version, serr
		}
		if derr := downloadWithVerify(dlClient, dlURL, destPath, entry.SHA256); derr != nil {
			return false, localVer.Version, derr
		}
	}

	newVerObj := LocalVersion{
		Version:   remoteVer,
		UpdatedAt: time.Now().UTC().Format(time.RFC3339),
	}
	if data, merr := json.MarshalIndent(newVerObj, "", "  "); merr == nil {
		_ = os.WriteFile(filepath.Join(baseDir, "version.json"), data, 0o644)
	}

	return true, remoteVer, nil
}

func main() {
	checkOnly := flag.Bool("check-only", false, "Check and apply updates without launching the game")
	flag.Parse()

	exePath, _ := os.Executable()
	baseDir := filepath.Dir(exePath)

	cfg := LauncherConfig{
		AutoUpdate:     true,
		GameExecutable: "ShowDoBuiu.exe",
	}
	if raw, err := os.ReadFile(filepath.Join(baseDir, "launcher_config.json")); err == nil {
		_ = json.Unmarshal(raw, &cfg)
	}
	if cfg.GameExecutable == "" {
		cfg.GameExecutable = "ShowDoBuiu.exe"
	}

	updated, newVer, err := checkAndApplyUpdate(baseDir, cfg, true)
	if err != nil {
		// Log silencioso; não impede o jogador de abrir o jogo offline!
		_ = os.WriteFile(filepath.Join(baseDir, "last_update_error.log"), []byte(err.Error()+"\n"), 0o644)
	} else if updated {
		showInfo("SHOW DO BUIU 3D Atualizado!", fmt.Sprintf("O jogo foi atualizado automaticamente para a versão v%s!\n\nClique em OK para entrar no estúdio!", newVer))
	}

	if *checkOnly {
		return
	}

	gamePath := filepath.Join(baseDir, cfg.GameExecutable)
	if runtime.GOOS != "windows" {
		return
	}
	cmd := exec.Command(gamePath)
	cmd.Dir = baseDir
	if err := cmd.Start(); err != nil {
		showError("SHOW DO BUIU 3D", "Não foi possível iniciar "+cfg.GameExecutable+":\n"+err.Error())
		os.Exit(1)
	}
}
