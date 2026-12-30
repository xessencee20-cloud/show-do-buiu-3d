# SHOW DO BUIU 3D — Edição Steam PC v3.0.0 (Godot 4)

Jogo 3D de estúdio de TV e *party game* para PC inspirado em **Show do Milhão** e **Brain Show**, construído em **Godot 4.4.1 (Forward+)** com dublagem neural HD PT-BR fluida (**Edge-TTS 96kbps** + **Piper offline**), **7 participantes oficiais** (`Buiu`, `Windust`, `Essency`, `Juju`, `Nynxy`, `Remix` e `Fainho`), **3 minigames em dinheiro**, **1.237 perguntas em PT-BR** com progressão de 4 níveis e **Launcher Auto-Updater via GitHub Releases**.

## Temporada Completa — 3 Minigames em Dinheiro (Quem tiver mais R\$ vence!)
1. **Minigame 1 — Show do Buiu:** Escada progressiva de 7 degraus (`Fácil` → `Média` → `Difícil` → `Nível Milhão`) até **R\$ 1.000.000**, com **6 Universitários VIP** (os amigos sentados nas outras cadeiras ganham **20% de bônus** quando ajudam!), Cartas, 2 Pulos e confirmação oficial *"Posso perguntar? Você tem certeza?"*.
2. **Minigame 2 — Roubo do Cofre (estilo Brain Show):** Cada um dos 7 amigos escolhe 1 entre 4 categorias e decide entre **Jogar Seguro (+R\$ 60.000)** ou **Roubar o Cofre de um Amigo** (acertou = rouba até **R\$ 50.000** direto do cofre do alvo; errou = o alvo defende e ganha **+R\$ 25.000**!).
3. **Minigame 3 — Grande Final: Tudo ou Nada:** 3 rodadas de aposta secreta (25%, 50%, 75% ou **ALL-IN 100%**, com crédito de virada de R\$ 40.000 para quem estiver zerado) — a **Rodada 3 vale DOBRO (2x)** antes do Grande Pódio com troféus e títulos especiais!

## Recursos Principais
- **Tela Inicial estilo Steam PC + Estúdio 3D Forward+ (Vulkan/D3D12):** câmera orbital ao vivo, `VolumetricFog`, 6 holofotes + `Follow-Spot`, reflexos `SSR`, **Coroa Dourada 3D flutuante** sobre a cabeça do líder em dinheiro, letreiro 3D e 3 canhões de confete.
- **7 Participantes VIP em Semicírculo + 9 Avatares Cozy Storybook 3D + 10 Animações Mixamo:** pose sentada real nos ossos, caminhada até a cadeira quente e reações ao vivo.
- **Narração Neural HD PT-BR Fluida (`buiu_tts.exe`):** vozes HD verificadas (**Thalita HD Multilíngue**, **Antônio**, **Andrew HD**, **Brian HD**, **Francisca**, **Ava HD**) em MP3 96kbps com naturalizador PT-BR (converte `R\$`, `%`, `#` e limpa artefatos de texto) + fallback de emergência 100% offline via Piper.
- **Auto-Updater via GitHub Releases (`ShowDoBuiu_Launcher.exe`):** verifica automaticamente novas versões em *Releases*, baixa apenas o patch leve (`ShowDoBuiu_Patch.pck`) com validação SHA-256 e abre o jogo atualizado.

## Como Instalar e Jogar (Windows)
1. Baixe **`ShowDoBuiu_Setup.exe`** na aba **Releases** deste repositório.
2. Execute o instalador e abra o jogo pelo atalho **SHOW DO BUIU 3D** na Área de Trabalho.

## Como Rodar os Testes Automatizados
```bash
# Testes End-to-End do jogo (24 testes em Godot 4.4.1 headless)
godot --headless --path . --script res://tests/run_e2e_tests.gd

# Testes unitários do Auto-Updater Launcher (Go)
cd tools/buiu_launcher && go test -v ./...
```
