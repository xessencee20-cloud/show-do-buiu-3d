package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func TestIsNewerVersion(t *testing.T) {
	if !isNewerVersion("v2.3.0", "2.2.0") {
		t.Fatal("expected 2.3.0 > 2.2.0")
	}
	if !isNewerVersion("v2.2.1", "2.2.0") {
		t.Fatal("expected 2.2.1 > 2.2.0")
	}
	if isNewerVersion("v2.2.0", "2.2.0") {
		t.Fatal("expected 2.2.0 == 2.2.0")
	}
	if isNewerVersion("v2.1.9", "2.2.0") {
		t.Fatal("expected 2.1.9 < 2.2.0")
	}
}

func TestAutoUpdaterDownloadsAndVerifiesPatch(t *testing.T) {
	tmpDir := t.TempDir()
	_ = os.WriteFile(filepath.Join(tmpDir, "version.json"), []byte(`{"version":"2.2.0"}`), 0o644)

	patchContent := []byte("GDPC_FAKE_PATCH_PAYLOAD_SHOW_DO_BUIU_V2_3_0")
	sum := sha256.Sum256(patchContent)
	patchSHA := hex.EncodeToString(sum[:])

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/repos/user/show-do-buiu-3d/releases/latest":
			_ = json.NewEncoder(w).Encode(GHRelease{
				TagName: "v2.3.0",
				Assets: []GHAsset{
					{Name: "update_manifest.json", BrowserDownloadURL: srv.URL + "/dl/update_manifest.json"},
					{Name: "ShowDoBuiu_Patch.pck", BrowserDownloadURL: srv.URL + "/dl/ShowDoBuiu_Patch.pck"},
				},
			})
		case "/dl/update_manifest.json":
			_ = json.NewEncoder(w).Encode(UpdateManifest{
				Version: "2.3.0",
				Files: []PatchFileEntry{
					{AssetName: "ShowDoBuiu_Patch.pck", TargetPath: "patches/update.pck", SHA256: patchSHA},
				},
			})
		case "/dl/ShowDoBuiu_Patch.pck":
			_, _ = w.Write(patchContent)
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	cfg := LauncherConfig{
		Repo:       "user/show-do-buiu-3d",
		APIBase:    srv.URL,
		AutoUpdate: true,
	}

	updated, newVer, err := checkAndApplyUpdate(tmpDir, cfg, false)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !updated || newVer != "2.3.0" {
		t.Fatalf("expected updated=true, newVer=2.3.0; got updated=%v newVer=%s", updated, newVer)
	}

	gotPatch, err := os.ReadFile(filepath.Join(tmpDir, "patches", "update.pck"))
	if err != nil || string(gotPatch) != string(patchContent) {
		t.Fatalf("patch file mismatch: err=%v content=%q", err, string(gotPatch))
	}

	// Second run must be a no-op since version.json is now 2.3.0
	updated2, _, err := checkAndApplyUpdate(tmpDir, cfg, false)
	if err != nil || updated2 {
		t.Fatalf("expected second check to be up-to-date, got updated=%v err=%v", updated2, err)
	}
}

func TestAutoUpdaterRawBranchChannel(t *testing.T) {
	tmpDir := t.TempDir()
	_ = os.WriteFile(filepath.Join(tmpDir, "version.json"), []byte(`{"version":"3.0.0"}`), 0o644)

	patchContent := []byte("GDPC_RAW_BRANCH_PATCH_V3_1_0")
	sum := sha256.Sum256(patchContent)
	patchSHA := hex.EncodeToString(sum[:])

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/user/show-do-buiu-3d/updates/update_manifest.json":
			_ = json.NewEncoder(w).Encode(UpdateManifest{
				Version: "3.1.0",
				Files: []PatchFileEntry{
					{AssetName: "ShowDoBuiu_Patch.pck", TargetPath: "patches/update.pck", SHA256: patchSHA},
				},
			})
		case "/user/show-do-buiu-3d/updates/ShowDoBuiu_Patch.pck":
			_, _ = w.Write(patchContent)
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	cfg := LauncherConfig{
		Repo:       "user/show-do-buiu-3d",
		APIBase:    srv.URL,
		RawBase:    srv.URL,
		AutoUpdate: true,
	}

	updated, newVer, err := checkAndApplyUpdate(tmpDir, cfg, false)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !updated || newVer != "3.1.0" {
		t.Fatalf("expected updated=true, newVer=3.1.0; got updated=%v newVer=%s", updated, newVer)
	}
	gotPatch, err := os.ReadFile(filepath.Join(tmpDir, "patches", "update.pck"))
	if err != nil || string(gotPatch) != string(patchContent) {
		t.Fatalf("raw channel patch mismatch: err=%v content=%q", err, string(gotPatch))
	}
}
