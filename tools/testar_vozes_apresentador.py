#!/usr/bin/env python3
"""
SHOW DO BUIU 3D — Teste Comparativo de Vozes de Apresentador (PT-BR Auditório de TV)

Gera as 3 falas clássicas de programa de auditório (Abertura empolgada, Suspense dramático e
Vitória explosiva) em todas as vozes neurais Edge-TTS HD disponíveis ao vivo (sem precisar
instalar bibliotecas externas — usa diretamente o motor nativo `buiu_tts(.exe)` do jogo!).

Uso:
    python3 tools/testar_vozes_apresentador.py [--out-dir ./vozes_teste] [--html ./testar_vozes_apresentador.html]
"""

from __future__ import annotations

import argparse
import base64
import html
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

# Vozes testadas ao vivo na API gratuita Edge-TTS (30/12/2026)
CANDIDATE_VOICES = [
    {
        "id": "pt-BR-AntonioNeural",
        "nome": "Antônio (PT-BR Nativo)",
        "perfil": "Apresentador Masculino Brasileiro Clássico",
        "destaque": "Sotaque 100% brasileiro nativo, dicção firme de auditório",
    },
    {
        "id": "fr-FR-RemyMultilingualNeural",
        "nome": "Remy HD (Multilíngue)",
        "perfil": "Voz Grave de Estúdio / Palco de TV",
        "destaque": "Timbre grave e encorpado com ótima entonação dramática em PT-BR",
    },
    {
        "id": "it-IT-GiuseppeMultilingualNeural",
        "nome": "Giuseppe HD (Multilíngue)",
        "perfil": "Apresentador Empolgado & Expressivo",
        "destaque": "Muita energia de auditório nas exclamações e comemorações",
    },
    {
        "id": "en-US-AndrewMultilingualNeural",
        "nome": "Andrew HD (Multilíngue)",
        "perfil": "Apresentador Carismático & Fluido",
        "destaque": "Ritmo suave e natural, excelente nas pausas de suspense",
    },
    {
        "id": "en-US-BrianMultilingualNeural",
        "nome": "Brian HD (Multilíngue)",
        "perfil": "Descontraído / Resenha com Amigos",
        "destaque": "Tom leve e animado, menos formal nas falas",
    },
    {
        "id": "de-DE-FlorianMultilingualNeural",
        "nome": "Florian HD (Multilíngue)",
        "perfil": "Locutor de Estúdio / Quiz Show",
        "destaque": "Voz limpa de locução profissional",
    },
    {
        "id": "pt-BR-ThalitaMultilingualNeural",
        "nome": "Thalita HD (PT-BR Nativo • Atual)",
        "perfil": "Apresentadora Brasileira Ultra Fluida (Referência)",
        "destaque": "Voz feminina padrão atual do jogo para comparação direta",
    },
]

# Vozes PT-BR masculinas bloqueadas na rota gratuita Edge-TTS (exigem Azure Speech pago)
AZURE_ONLY_PTBR_VOICES = [
    "pt-BR-FabioNeural",
    "pt-BR-HumbertoNeural",
    "pt-BR-DonatoNeural",
    "pt-BR-JulioNeural",
    "pt-BR-ValerioNeural",
]

SCENES = [
    {
        "key": "abertura",
        "titulo": "1. Abertura Empolgada",
        "badge": "rate +12% • pitch +4Hz",
        "rate": "+12%",
        "pitch": "+4Hz",
        "texto": "Boa noite, Brasil! Está no ar o Show do Buiu! Quem será que sai milionário hoje?!",
    },
    {
        "key": "suspense",
        "titulo": "2. Suspense Dramático",
        "badge": "rate -8% • pitch -2Hz",
        "rate": "-8%",
        "pitch": "-2Hz",
        "texto": "Paaara tudo! Olha bem pra essa pergunta... Você tem certeza absoluta disso, ou vai pedir ajuda pros universitários?!",
    },
    {
        "key": "vitoria",
        "titulo": "3. Vitória Explosiva",
        "badge": "rate +15% • pitch +6Hz",
        "rate": "+15%",
        "pitch": "+6Hz",
        "texto": "É... resposta... CERTA! Mandou muito bem, tá no bolso!",
    },
]


def find_tts_binary(repo_root: Path, explicit_bin: str | None) -> Path | None:
    if explicit_bin:
        p = Path(explicit_bin)
        if p.is_file():
            return p
    is_win = platform.system().lower().startswith("win")
    candidates = []
    if is_win:
        candidates += [
            repo_root / "build" / "win64" / "buiu_tts.exe",
            repo_root / "buiu_tts.exe",
        ]
    else:
        candidates += [
            Path("/tmp/buiu_tts_linux"),
            repo_root / "tools" / "buiu_tts" / "buiu_tts",
            repo_root / "buiu_tts",
        ]
    for c in candidates:
        if c.is_file():
            return c
    return None


def synthesize_clip(tts_bin: Path, voice_id: str, scene: dict, out_mp3: Path) -> tuple[bool, int, str]:
    if out_mp3.is_file() and out_mp3.stat().st_size > 256:
        return True, out_mp3.stat().st_size, "CACHED"
    cmd = [
        str(tts_bin),
        "--test",
        scene["texto"],
        "--voice",
        voice_id,
        "--rate",
        scene["rate"],
        "--pitch",
        scene["pitch"],
        "--out",
        str(out_mp3),
    ]
    last_err = ""
    for _attempt in range(3):
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=25)
        if proc.returncode == 0 and out_mp3.is_file() and out_mp3.stat().st_size > 256:
            return True, out_mp3.stat().st_size, proc.stdout.strip()
        last_err = (proc.stderr or proc.stdout).strip()
    return False, 0, last_err


def build_html_player(results: list[dict], out_html: Path) -> None:
    cards_html = []
    for v in results:
        clips_html = []
        for c in v["clips"]:
            b64 = base64.b64encode(Path(c["path"]).read_bytes()).decode("ascii")
            clips_html.append(
                f"""
                <div class="clip-row">
                  <div class="clip-meta">
                    <span class="clip-title">{html.escape(c['titulo'])}</span>
                    <span class="clip-badge">{html.escape(c['badge'])}</span>
                  </div>
                  <p class="clip-quote">"{html.escape(c['texto'])}"</p>
                  <audio controls preload="none" src="data:audio/mpeg;base64,{b64}"></audio>
                </div>
                """
            )
        cards_html.append(
            f"""
            <section class="voice-card">
              <div class="voice-head">
                <div>
                  <h2>{html.escape(v['nome'])}</h2>
                  <div class="voice-sub">{html.escape(v['perfil'])} &bull; <code>{html.escape(v['id'])}</code></div>
                </div>
                <span class="ok-pill">Edge-TTS HD 96kbps</span>
              </div>
              <p class="voice-note">{html.escape(v['destaque'])}</p>
              <div class="clips-grid">{''.join(clips_html)}</div>
            </section>
            """
        )

    blocked_tags = " ".join(f"<code>{html.escape(vid)}</code>" for vid in AZURE_ONLY_PTBR_VOICES)

    doc = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Show do Buiu 3D — Comparador de Vozes do Apresentador</title>
<style>
  :root {{
    --bg: #070d1c;
    --card: #0e182e;
    --card-border: #1e335c;
    --green: #22c55e;
    --gold: #facc15;
    --sky: #38bdf8;
    --text: #f1f5f9;
    --muted: #94a3b8;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    padding: 24px 18px 48px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    background: radial-gradient(circle at top, #0e2246 0%, var(--bg) 55%);
    color: var(--text);
  }}
  .wrap {{ max-width: 1080px; margin: 0 auto; }}
  header {{
    background: linear-gradient(135deg, #0b1c3a, #092927);
    border: 1px solid #1f4d43;
    border-radius: 16px;
    padding: 20px 24px;
    margin-bottom: 20px;
  }}
  header h1 {{
    margin: 0 0 6px;
    font-size: 24px;
    color: var(--gold);
    letter-spacing: 0.3px;
  }}
  header p {{ margin: 0; color: #cbd5e1; font-size: 14px; line-height: 1.5; }}
  .notice {{
    background: rgba(245, 158, 11, 0.12);
    border: 1px solid rgba(250, 204, 21, 0.35);
    border-radius: 12px;
    padding: 12px 16px;
    margin-bottom: 22px;
    font-size: 13px;
    color: #fde68a;
    line-height: 1.55;
  }}
  .notice code {{
    background: rgba(15, 23, 42, 0.7);
    padding: 2px 6px;
    border-radius: 6px;
    color: #fca5a5;
    font-size: 12px;
  }}
  .voice-card {{
    background: var(--card);
    border: 1px solid var(--card-border);
    border-radius: 16px;
    padding: 18px 20px;
    margin-bottom: 16px;
    box-shadow: 0 10px 30px rgba(0,0,0,0.35);
  }}
  .voice-head {{
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 12px;
    flex-wrap: wrap;
  }}
  .voice-head h2 {{ margin: 0; font-size: 19px; color: #ffffff; }}
  .voice-sub {{ font-size: 13px; color: var(--muted); margin-top: 3px; }}
  .voice-sub code {{ color: var(--sky); background: rgba(56,189,248,0.12); padding: 2px 6px; border-radius: 6px; }}
  .ok-pill {{
    background: rgba(34, 197, 94, 0.16);
    border: 1px solid rgba(34, 197, 94, 0.5);
    color: #86efac;
    font-size: 12px;
    font-weight: 600;
    padding: 4px 10px;
    border-radius: 999px;
  }}
  .voice-note {{ margin: 10px 0 14px; font-size: 13.5px; color: #cbd5e1; }}
  .clips-grid {{
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(290px, 1fr));
    gap: 12px;
  }}
  .clip-row {{
    background: rgba(7, 13, 28, 0.72);
    border: 1px solid #1e293b;
    border-radius: 12px;
    padding: 12px;
  }}
  .clip-meta {{
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 8px;
    margin-bottom: 6px;
  }}
  .clip-title {{ font-weight: 700; font-size: 13px; color: var(--gold); }}
  .clip-badge {{ font-size: 11px; color: #93c5fd; background: rgba(59,130,246,0.14); padding: 2px 7px; border-radius: 999px; }}
  .clip-quote {{ margin: 0 0 10px; font-size: 12.5px; color: #cbd5e1; line-height: 1.4; min-height: 48px; }}
  audio {{ width: 100%; height: 36px; }}
</style>
</head>
<body>
  <div class="wrap">
    <header>
      <h1>★ SHOW DO BUIU 3D — Teste Comparativo de Vozes do Apresentador</h1>
      <p>Ouça as 3 falas de auditório (<strong>Abertura Empolgada</strong>, <strong>Suspense Dramático</strong> e <strong>Vitória Explosiva</strong>) gravadas ao vivo em 96 kbps com perfis de emoção no motor nativo <code>buiu_tts</code>. Escolha sua favorita para travarmos como voz oficial!</p>
    </header>
    <div class="notice">
      <strong>Nota técnica (teste ao vivo na API gratuita do Edge-TTS):</strong> As vozes masculinas {blocked_tags} retornam áudio vazio na rota gratuita do Edge-TTS (ficam restritas ao Azure Speech pago). Todas as <strong>{len(results)} vozes abaixo</strong> estão 100% livres, testadas agora e já integradas ao jogo!
    </div>
    {''.join(cards_html)}
  </div>
</body>
</html>
"""
    out_html.parent.mkdir(parents=True, exist_ok=True)
    out_html.write_text(doc, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Gera amostras comparativas de vozes PT-BR para o Show do Buiu 3D")
    parser.add_argument("--bin", dest="tts_bin", default=None, help="Caminho para o binário buiu_tts(.exe)")
    parser.add_argument("--out-dir", default="/tmp/vozes_teste_buiu", help="Pasta de saída dos MP3s")
    parser.add_argument("--html", default="", help="Opcional: gerar player HTML interativo com os MP3s embutidos")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    tts_bin = find_tts_binary(repo_root, args.tts_bin)
    if tts_bin is None:
        print("ERRO: Binário buiu_tts não encontrado. Compile com: go build -o /tmp/buiu_tts_linux ./tools/buiu_tts", file=sys.stderr)
        return 1

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    print(f"Usando motor nativo: {tts_bin}")
    print(f"Salvando amostras em: {out_dir}\n")

    results = []
    for voice in CANDIDATE_VOICES:
        vid = voice["id"]
        print(f"=== {voice['nome']} ({vid}) ===")
        v_clips = []
        all_ok = True
        for sc in SCENES:
            mp3_path = out_dir / f"{vid}_{sc['key']}.mp3"
            ok, nbytes, info = synthesize_clip(tts_bin, vid, sc, mp3_path)
            status = f"OK ({nbytes:,} bytes)" if ok else f"FALHA ({info})"
            print(f"  [{sc['key']:8s}] {status}")
            if ok:
                v_clips.append({**sc, "path": str(mp3_path), "bytes": nbytes})
            else:
                all_ok = False
        if all_ok and v_clips:
            results.append({**voice, "clips": v_clips})
        print()

    print(f"Concluído: {len(results)}/{len(CANDIDATE_VOICES)} vozes sintetizadas com 3/3 falas!")
    if args.html:
        html_path = Path(args.html)
        build_html_player(results, html_path)
        print(f"Player HTML interativo salvo em: {html_path} ({html_path.stat().st_size:,} bytes)")
    return 0 if results else 2


if __name__ == "__main__":
    raise SystemExit(main())
