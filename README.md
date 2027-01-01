# SHOW DO BUIU 3D — Edição Steam PC v3.5.0 (Godot 4)

Jogo 3D de estúdio de TV para PC inspirado no **Show do Milhão do PicPay** e **Brain Show**, construído em **Godot 4.4.1 (Forward+)** com **layout de TV 50/50 ao vivo**, **Jogador como Apresentador + Painel de Escolha de Perguntas**, **todos os 7 bonecos 3D customizados coloridos e animados** (`Buiu`, `Windust`, `Essency` em cadeira de rodas motorizada, `Juju`, `Nynxy`, `Remix` e `Fainho`), dublagem neural HD PT-BR fluida (**Edge-TTS 96kbps** + **Piper offline**), **Vestiário 3D / Loja de Skins**, **2 minigames principais em dinheiro**, **1.237 perguntas em PT-BR** com progressão de 4 níveis e **Launcher Auto-Updater via GitHub**.

## Novidades da v4.5.0 — Histórico, bonecos vivos e instalador novo
- **Histórico** (botão no menu e no pódio): ranking entre partidas, recordes, últimas partidas e 9 títulos, como Rei dos Universitários e Maior Pé-Frio. Numa sala, a partida também entra no histórico de cada amigo que joga pelo PC. Código em `scripts/Historico.gd` e `scripts/TelaHistorico.gd`; os dados ficam em `user://historico.json`.
- **Bonecos vivos:** 26 gestos calculados no próprio jogo (`scripts/Gestos.gd`): levantam da cadeira e pulam, põem a mão na cabeça ao errar, roem a unha no suspense. Quem apresenta gesticula conforme o tom da fala e anda pelo palco. O Essency ganhou esqueleto e mexe braços e cabeça na cadeira motorizada. Não depende mais de animações externas.
- **Câmera do resultado** mostra de frente quem respondeu.
- **Instalador novo:** já vem com tudo da v4.5.0. Para gerar: `installer/montar.sh`.

## Novidades da v4.4.0 — Cada um vê o palco no próprio PC
- **Entrar na sala:** quem tem o jogo instalado digita o código e vê o palco 3D, a câmera, o telão e ouve a voz no próprio PC. Dá para misturar com quem joga pelo celular, entrar no meio e voltar depois de uma queda.
- **Sentar aqui:** quem abriu a sala também pode jogar ou apresentar pelo próprio PC.
- **Mais 1.189 perguntas** (2.426 no total), com reforço nos níveis Difícil e Milhão. O jogo lembra o que já saiu e alterna as categorias. Para acrescentar mais: `tools/perguntas/` e `python3 tools/perguntas/juntar.py`.
- Como funciona: o PC anfitrião manda o estado e os movimentos do palco (`_eco` em `scripts/Main.gd`) e cada convidado repete localmente (`scripts/Convidado.gd`).

## Novidades da v4.3.1 — Sala pela internet
- A sala abre direto pela internet, no servidor gratuito do jogo, sem configurar nada. Um botão troca para rede local ou Radmin.
- Em PC lento, o servidor local ganhou mais tempo para abrir.

## Novidades da v4.3.0 — Multiplayer seguro e voz junto com a legenda
- **Voz e legenda juntas:** a fala começa assim que a primeira frase fica pronta, a legenda acompanha o que está sendo dito e as próximas falas são gravadas enquanto a pergunta atual está no ar.
- **Multiplayer:** o PC mostra o palco e cada amigo joga pelo celular ou navegador. Quem apresenta escolhe a pergunta, revela a resposta e avança o programa pelo próprio celular.
- **Quedas:** o lugar de quem cai fica guardado. Se a pessoa não voltar em 30 segundos, o jogo segue.
- **Segurança:** a sala só obedece a quem a criou, ninguém entra no lugar de outro, o gabarito vai só para quem apresenta e há limite de mensagens, conexões e tentativas. Testes em `tools/buiu_relay/seguranca_test.go`.

### Como jogar com os amigos
1. No menu, abra a sala online, espere aparecer o código e mande o link. Cada um abre no celular ou no navegador, de qualquer lugar.
2. O servidor é gratuito (`https://show-do-buiu.onrender.com`) e dorme quando ninguém usa: a primeira sala do dia pode demorar cerca de 1 minuto para abrir.
3. **Sem internet, ou com Radmin/Hamachi:** na sala, toque em "Mudar para rede local ou Radmin". O Windows pergunta se o `buiu_relay.exe` pode usar a rede: permita.

## Novidades da v4.2.0 — 16 perguntas até o milhão e dublagem de auditório
- **Programa completo:** 16 perguntas em 3 rodadas mais a pergunta do milhão (sem ajuda, 20 segundos, tudo ou nada). O modo rápido, com 7, continua em Ajustes.
- **Placas:** nova ajuda em que a plateia levanta A, B, C ou D. Agora são 3 pulos.
- **Apresentador revela:** quem apresenta escolhe a hora de mostrar o resultado, com rufar de tambor.
- **Dublagem:** cada fala tem vários tons e pausas (`tools/buiu_tts/cena.go`), roteiro novo em `scripts/HostLines.gd`, voz que combina com quem apresenta e reação já gravada antes do resultado.
- **Sons novos:** palmas, ovação, rufo, "ohhh" da plateia e vinheta de rodada.

## Novidades da v4.1.0 — Bonecos fofinhos
- **7 bonecos novos**, esculpidos a partir das imagens em A-pose: cabeça grande, olhos grandes, acabamento de brinquedo. O Essency vem na cadeira motorizada.
- **Rosto vivo:** piscam e o apresentador mexe a boca quando fala (`scripts/FaceFx.gd`).
- Chapéus, coroa do líder, câmera da pergunta, retratos e plateia ajustados aos novos bonecos.
- Ferramentas: `tools/bonecos_fofinhos/` (`all.sh` refaz tudo; os caminhos apontam para as imagens de origem).

## Novidades da v4.0.0 — Reforma geral
- **Bonecos com proporção adulta:** os 7 personagens usam os modelos realistas, com textura 2048 px refeita e esqueleto novo.
- **Estúdio novo:** piso de LED, palco em degraus, telão animado, parede de ripas, feixes de luz e plateia 3D com a cara da turma.
- **Interface nova:** menu, vestiário com retratos, pergunta no terço inferior da tela com o participante em destaque, alternativas A–D.
- **Ritmo de TV:** suspense antes de revelar a resposta e pódio com os três primeiros no palco.
- **Perguntas:** artigos corrigidos ("capital da Bolívia", "fica o Japão").
- Ferramentas usadas na reforma: `tools/reforma_v4/` e `tools/corrigir_artigos.py`.

## Novidades da v3.9.0 — Bonecos repintados
- **7 bonecos repintados em 360° (textura 2048 px):** sem escudo/botões/gola repetidos nas costas, sem a faixa bege no pescoço, sem manchas brancas nos sapatos. Arquivos em `assets/characters/`.
- **Pesos do esqueleto refeitos:** acabaram as pontas soltas nos cotovelos.
- **Acabamento de vinil:** brilho suave e contorno de luz nos personagens.
- **Perguntas:** alternativas embaralhadas, texto maior e cronômetro pausado durante Cartas e Universitários.

## Novidades da v3.5.0 — Layout TV Show do Milhão 50/50 + Jogador Apresentador!
- **Tela de Resposta 50/50 estilo Show do Milhão (PicPay):** metade esquerda com faixa verde vibrante da pergunta, 4 barras azuis numeradas (`1–4`), escada progressiva e caixas verdes **`ERRAR` / `PARAR` / `ACERTAR`**; metade direita aberta com **close-up 3D ao vivo** no participante respondendo e **crachá de lapela TV** (`[3] ESSENCY`, `[5] NYNXY`, etc.)!
- **Qualquer Amigo Pode Ser o Apresentador no Lobby:** no Vestiário 3D (`★ Virar Apresentador` ou aba `Estúdio`), escolha um dos 7 amigos para subir ao púlpito de Apresentador com seu próprio boneco 3D (ocultando automaticamente sua cadeira VIP para não duplicar!) enquanto os outros 6 competem.
- **Painel de Escolha de Perguntas do Apresentador (Modo Host):** antes de cada rodada, o apresentador escolhe qual pergunta mandar para o amigo entre **4 sugestões do nível atual**, pode filtrar por categoria, sortear novas 4, manter o gabarito oculto (seguro para compartilhar tela no Discord!) ou **escrever uma pergunta própria na hora**!

## Temporada Oficial — 2 Minigames em Dinheiro (Quem tiver mais R$ vence!)
1. **Minigame 1 — Show do Buiu (Show do Milhão):** Escada progressiva de 7 degraus (`Fácil` → `Média` → `Difícil` → `Nível Milhão`) até **R$ 1.000.000**, com **Universitários VIP** (+20% de bônus!), Cartas, 2 Pulos e confirmação oficial *"Posso perguntar? Você tem certeza?"*.
2. **Minigame 2 — Duelo X1: Mata-Mata (10v10):** Cada jogador escolhe um adversário para um **X1 de 10 perguntas para cada um** (com progressão até nível Milhão e **Morte Súbita** em caso de empate). **Quem perder zera o cofre (perde os pontos)** e o vencedor fatura o prêmio!

## Auto-Updater Nativo (`ShowDoBuiu_Launcher.exe`)
Quem já instalou não precisa baixar o instalador de novo: ao abrir pelo atalho **SHOW DO BUIU 3D**, o Launcher baixa a versão mais nova da branch `updates`, confere o SHA-256 e atualiza o jogo.
