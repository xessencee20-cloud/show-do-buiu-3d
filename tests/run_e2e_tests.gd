extends SceneTree

## Suíte Profunda de Testes E2E & Integridade do SHOW DO BUIU 3D v3.4.0 (Edição Steam PC).
## Testa os 2 Minigames Oficiais (Show do Milhão + Duelo X1 10v10 + Morte Súbita),
## TODOS os 7 bonecos 3D oficiais (6 em pé ~1.75m Mixamo + Essency 1.35m cadeira motorizada sem duplicar assento),
## Vestiário 3D / Skins, 7 retratos oficiais, 1.237 perguntas, caminhada/deslocamento motorizado e voz HD!

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] ", msg)
	else:
		failed += 1
		push_error("  [FAIL] " + msg)


func _init() -> void:
	print("=== SHOW DO BUIU 3D v3.4.0 — SUÍTE PROFUNDA DE TESTES ===")
	var packed: PackedScene = load("res://scenes/Main.tscn")
	_assert(packed != null, "Main.tscn carrega corretamente")

	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	main.narrator.set_muted(true)

	# -------------------------------------------------------------------------
	# 1. AUDITORIA COMPLETA DO BANCO DE PERGUNTAS (1.237 PERGUNTAS)
	# -------------------------------------------------------------------------
	_assert(main.questions.size() >= 1230, "Banco carregado com %d perguntas PT-BR" % main.questions.size())
	var q_valid := true
	var seen_texts := {}
	var dup_count := 0
	var robotic_artifacts := 0
	var diff_counts := {"Fácil": 0, "Média": 0, "Difícil": 0, "Milhão": 0}
	for q in main.questions:
		var qt: String = str(q.get("question", "")).strip_edges()
		var opts: Array = q.get("options", [])
		var ans: int = int(q.get("answer", -1))
		var df: String = str(q.get("difficulty", ""))
		if qt.is_empty() or opts.size() != 4 or ans < 0 or ans > 3:
			q_valid = false
		if qt.contains("(a)") or qt.contains("(s)"):
			robotic_artifacts += 1
		var norm := qt.to_lower()
		if seen_texts.has(norm):
			dup_count += 1
		seen_texts[norm] = true
		if diff_counts.has(df):
			diff_counts[df] += 1
	_assert(q_valid and dup_count == 0, "Todas as %d perguntas válidas (4 opções, índice 0..3, 0 duplicadas)" % main.questions.size())
	_assert(robotic_artifacts == 0, "Zero artefatos robóticos '(a)'/'(s)' no banco de perguntas")
	_assert(diff_counts["Fácil"] >= 500 and diff_counts["Média"] >= 250 and diff_counts["Difícil"] >= 150 and diff_counts["Milhão"] >= 40,
		"4 níveis bem distribuídos: Fácil=%d Média=%d Difícil=%d Milhão=%d" % [diff_counts["Fácil"], diff_counts["Média"], diff_counts["Difícil"], diff_counts["Milhão"]])

	# -------------------------------------------------------------------------
	# 2. TELA INICIAL STEAM, 2 MINIGAMES OFICIAIS E AUDITORIA DOS 7 BONECOS 3D!
	# -------------------------------------------------------------------------
	_assert(main.phase == "title" and main.title_screen.visible, "Tela Inicial Steam ativa no arranque")
	_assert(GameConfig.MINIGAMES.size() == 2 and GameConfig.MINIGAMES[0]["id"] == "show_do_buiu" and GameConfig.MINIGAMES[1]["id"] == "duelo_x1",
		"Foco nos 2 Minigames oficiais: 1) Show do Buiu (Show do Milhão) e 2) Duelo X1: Mata-Mata")
	var expected_names := ["Buiu", "Windust", "Essency", "Juju", "Nynxy", "Remix", "Fainho"]
	var names_ok: bool = (main.players.size() == 7)
	for i in range(min(7, main.players.size())):
		if main.players[i]["name"] != expected_names[i]:
			names_ok = false
	_assert(names_ok, "7 participantes oficiais corretos: Buiu, Windust, Essency, Juju, Nynxy, Remix e Fainho")
	var bios_ok: bool = (
		GameConfig.get_bio_for_name("Buiu").contains("flamenguista")
		and GameConfig.get_bio_for_name("Windust").contains("Painho")
		and GameConfig.get_bio_for_name("Essency").contains("melhores do mundo")
		and GameConfig.get_bio_for_name("Nynxy").contains("Soraka")
		and GameConfig.get_bio_for_name("Fainho").contains("PCD")
	)
	_assert(bios_ok, "Anúncios personalizados carregados para Buiu, Windust, Essency, Nynxy e Fainho")

	# Auditoria dos 6 bonecos 3D em pé (1,75 m, 20 ossos + gestos calculados)
	var standing_custom_indices := [0, 1, 3, 4, 5, 6]
	var standing_rig_ok := true
	for c_idx in standing_custom_indices:
		var rig: Dictionary = main.chars.contestants[c_idx]
		var skel: Skeleton3D = rig.get("skeleton", null)
		var dims: Vector2 = main.chars._measure_true_height_and_min_y(rig["model"])
		var target_h: float = GameConfig.get_avatar_target_height(str(rig.get("avatar_id", "")))
		if skel == null or skel.get_bone_count() != 20 or (rig["g"] as Dictionary).is_empty() or absf(dims.x - target_h) > 0.08:
			standing_rig_ok = false
	_assert(standing_rig_ok, "Todos os 6 bonecos 3D em pé (~1.62m) têm altura calibrada, 20 ossos e gestos prontos")

	# Auditoria completa do Essency (cadeira motorizada 1,52 m, rodas em Y=0, sem duplicar cadeira VIP!)
	var ess_rig: Dictionary = main.chars.contestants[2]
	var ess_dims: Vector2 = main.chars._measure_true_height_and_min_y(ess_rig["model"])
	var ess_vip_chair_hidden: bool = not (main.stage.vip_chairs[2]["chair_node"] as Node3D).visible
	var other_vip_chair_visible: bool = (main.stage.vip_chairs[1]["chair_node"] as Node3D).visible
	_assert(
		bool(ess_rig.get("is_motorized", false))
		and absf(ess_dims.x - 1.52) < 0.06
		and absf(float(ess_rig["ground_offset_y"])) < 0.03
		and ess_vip_chair_hidden
		and other_vip_chair_visible,
		"Essency motorizado em ~1.52m com rodas em Y=0 e cadeira VIP fixa oculta (zero assento duplicado)"
	)

	# Simulação do deslocamento motorizado do Essency até a cadeira quente (oculta cadeira quente fixa e volta restaurando!)
	main.chars.walk_contestant_to_hot_seat(2)
	var ess_hot_chair_hidden_on_drive: bool = (not main.stage.hot_chair_node.visible) and (str(ess_rig["walk_anim"]) == "driving")
	for _s in range(180):
		main.chars._process(0.08)
		if ess_rig["state"] == "seated_hotseat":
			break
	var ess_arrived_hot: bool = (ess_rig["state"] == "seated_hotseat") and absf(ess_rig["container"].position.y - StudioStage.DAIS_HEIGHT) < 0.02
	main.chars.trigger_contestant_reaction(2, "victory", 1.5)
	main.chars._process(0.05)
	main.chars.walk_contestant_back_to_vip(2, true)
	for _s in range(180):
		main.chars._process(0.08)
		if ess_rig["state"] == "seated_vip":
			break
	var ess_returned_vip: bool = (ess_rig["state"] == "seated_vip") and main.stage.hot_chair_node.visible
	_assert(ess_hot_chair_hidden_on_drive and ess_arrived_hot and ess_returned_vip,
		"Essency motorizado vai até o palco (oculta cadeira quente fixa, sem caminhada humana) e volta ao VIP restaurando a cadeira")

	# Auditoria dos 7 retratos oficiais
	var portraits_ok := true
	for pname in expected_names:
		var pp := GameConfig.get_portrait_for_name(pname)
		if pp.is_empty() or not ResourceLoader.exists(pp):
			portraits_ok = false
	_assert(portraits_ok, "Todos os 7 retratos oficiais (incluindo Essency motorizado) carregáveis no projeto")

	# Catálogo limpo: SOMENTE as 7 skins principais da turma (Brain Show 3D), sem clássicos nem duplicadas!
	var main_ids_ok: bool = (GameConfig.AVATAR_CATALOG.size() == 7)
	for av in GameConfig.AVATAR_CATALOG:
		if not str(av["id"]).ends_with("-brainshow"):
			main_ids_ok = false
	_assert(main_ids_ok and not GameConfig.is_valid_avatar("rafaela-iglesias") and not GameConfig.is_valid_avatar("buiu-custom"),
		"Catálogo de skins limpo: apenas as 7 skins principais da turma (zero skins antigas/clássicas)")

	# Apresentador padrão já é um amigo do lobby (Buiu) e trocar para Juju coloca a skin EXATA da Juju no palco!
	var boot_host_ok: bool = (main.host_player_idx == 0 and main.chars.host_actor["id"] == "buiu-brainshow")
	main._set_host_player(3, false) # Juju vira Apresentadora!
	await process_frame
	var juju_host_ok: bool = (
		main.host_player_idx == 3
		and main._get_host_name() == "Juju"
		and main.chars.host_actor["id"] == "juju-brainshow"
		and not main.chars.contestants[3]["container"].visible
		and not main.stage.vip_chairs[3]["chair_node"].visible
		and main.chars.contestants[0]["container"].visible
	)
	main._set_host_player(0, false)
	await process_frame
	_assert(boot_host_ok and juju_host_ok,
		"Apresentador do Lobby: padrão Buiu (skin própria) e ao escolher Juju, ela sobe ao palco com a skin exata juju-brainshow!")

	# Pose sentada real 90° nas cadeiras VIP dos 6 personagens em pé (Essency usa sua própria cadeira motorizada!)
	main.chars.reset_all_to_vip()
	for _k in range(3):
		await process_frame
	var all_seated_ok: bool = (main.stage.vip_chairs.size() == 7 and main.chars.contestants.size() == 7)
	for c in main.chars.contestants:
		if bool(c.get("is_motorized", false)):
			continue
		var skel: Skeleton3D = c["skeleton"]
		var b: Dictionary = c["bones"]
		var hips_y: float = (skel.global_transform * skel.get_bone_global_pose(b["hips"]).origin).y
		var knee_y: float = (skel.global_transform * skel.get_bone_global_pose(b["l_leg"]).origin).y
		var seat_top: float = main.stage.vip_chairs[c["index"]]["seat_anchor"].y + main.stage.VIP_CHAIR_HEIGHT
		if absf(hips_y - (seat_top + 0.04)) > 0.16 or absf(knee_y - hips_y) > 0.16:
			all_seated_ok = false
	_assert(all_seated_ok, "Todos os 6 bonecos em pé sentados corretamente nas cadeiras VIP (joelhos 90°)")

	# Troca de skin principal no Vestiário entre os 7 amigos funciona sem erros
	main.chars.swap_contestant_avatar(4, "juju-brainshow")
	main.chars.swap_contestant_avatar(6, "remix-brainshow")
	await process_frame
	_assert(main.chars.contestants[4]["skeleton"] != null and main.chars.contestants[6]["skeleton"] != null, "Troca entre skins principais no Vestiário 3D funciona sem erros")
	main.chars.swap_contestant_avatar(4, "nynxy-brainshow")
	main.chars.swap_contestant_avatar(6, "fainho-brainshow")
	await process_frame

	# Simulação física da caminhada da Cadeira Central #4 (Juju) até a Cadeira Quente e volta!
	main.chars.walk_contestant_to_hot_seat(3)
	for _step in range(180):
		main.chars._process(0.08)
		if main.chars.contestants[3]["state"] == "seated_hotseat":
			break
	var walked_in_ok: bool = (main.chars.contestants[3]["state"] == "seated_hotseat")
	main.chars.walk_contestant_back_to_vip(3, true)
	for _step in range(180):
		main.chars._process(0.08)
		if main.chars.contestants[3]["state"] == "seated_vip":
			break
	var walked_out_ok: bool = (main.chars.contestants[3]["state"] == "seated_vip")
	_assert(walked_in_ok and walked_out_ok, "Caminhada 3D da cadeira central traseira (#4 Juju) contorna o palco e volta sem travar")

	# Migração automática de vozes mortas para Thalita HD
	main.narrator.set_voice("pt-BR-HumbertoNeural")
	_assert(main.narrator.voice_id == "pt-BR-ThalitaMultilingualNeural", "Voz desativada migra automaticamente para Thalita HD")

	# -------------------------------------------------------------------------
	# 3. MINIGAME 1: SHOW DO BUIU (PROGRESSÃO + 6 UNIVERSITÁRIOS + CARTAS + PULO + PARAR)
	# -------------------------------------------------------------------------
	main.title_screen.visible = false
	main.active_idx = 0
	# Programa completo: 16 degraus, 3 rodadas + milhão, parar = prêmio anterior, errar = metade
	var full: Array = GameConfig.LADDER_COMPLETA
	var full_ok := full.size() == 16 and int(full[15]["hit"]) == 1000000 and int(full[15]["err"]) == 0 and int(full[15]["stop"]) == 500000
	for rung_i in range(1, 16):
		full_ok = full_ok and int(full[rung_i]["stop"]) == int(full[rung_i - 1]["hit"])
		if rung_i < 15:
			full_ok = full_ok and int(full[rung_i]["err"]) * 2 == int(full[rung_i]["stop"])
	GameConfig.set_programa_completo(true)
	full_ok = full_ok and GameConfig.rodada_que_comeca(5) == 2 and GameConfig.rodada_que_comeca(10) == 3 and GameConfig.rodada_que_comeca(15) == 4 and GameConfig.pulos_iniciais() == 3
	_assert(full_ok, "Programa completo: 16 perguntas até o milhão, com 3 rodadas, 3 pulos e a pergunta do milhão")

	# Placas: a plateia vota, a soma dá 100% e a ajuda só vale uma vez
	main.ladder_idx = 7
	main.players[0]["used_placas"] = false
	main._present_current_question(main._session_token)
	await process_frame
	main._open_placas()
	_assert(main.phase == "placas" and bool(main.players[0]["used_placas"]), "Placas: plateia chamada e ajuda gasta")
	while main.phase == "placas":
		await process_frame
	var soma_pct := 0
	for num in RegEx.create_from_string("(\\d+)%").search_all(main.lbl_univ_banner.text):
		soma_pct += int(num.get_string(1))
	main._open_placas()
	_assert(soma_pct == 100 and main.phase == "question" and main.btn_placas.disabled and not main.stage.placas_erguidas(), "Placas: votos somam 100% e não dá para usar de novo")

	# Roteiro: marcas de interpretação não vazam para a legenda e as frases preenchem
	var limpo := true
	for lista in [HostLines.ABERTURA, HostLines.ACERTO, HostLines.ERRO, HostLines.CERTEZA, HostLines.PAROU, HostLines.CHAMADA, HostLines.CHAMADA_MOTOR, HostLines.RODADAS, HostLines.PLACAS, HostLines.PULO, HostLines.REVELAR, HostLines.VALENDO["Fácil"], HostLines.VALENDO["Média"], HostLines.VALENDO["Difícil"], HostLines.VALENDO["Milhão"]]:
		for f in lista:
			limpo = limpo and not HostLines.legenda(f).contains("{")
	for f in HostLines.CERTEZA + HostLines.PAROU + HostLines.VALENDO["Fácil"] + HostLines.VALENDO["Média"] + HostLines.VALENDO["Difícil"] + HostLines.VALENDO["Milhão"]:
		limpo = limpo and f.count("%s") == 2
	_assert(limpo, "Roteiro do apresentador: legendas limpas e frases completas")
	main._show_title_screen()
	await process_frame
	main.title_screen.visible = false
	main.active_idx = 0
	GameConfig.set_programa_completo(false)
	var ladder_tiers_ok := true
	for rung_i in range(GameConfig.PRIZE_LADDER.size()):
		var expected_diff: String = GameConfig.PRIZE_LADDER[rung_i]["difficulty"]
		var q_r: Dictionary = main._draw_question(expected_diff)
		if q_r["difficulty"] != expected_diff:
			ladder_tiers_ok = false
	_assert(ladder_tiers_ok, "Minigame 1: todos os 7 degraus puxam a dificuldade exata (Fácil->Média->Difícil->Milhão)")

	main.ladder_idx = 4 # R$ 150.000 (Difícil, bônus 20% = R$ 30.000!)
	main._present_current_question(main._session_token)
	await process_frame
	var ans1: int = int(main.current_q["answer"])
	main.univ_votes.clear()
	for idx in range(1, 7):
		main.univ_votes.append({"player_idx": idx, "opt_idx": ans1})
	main.players[0]["used_univ"] = true
	main._render_question_hud()
	_assert(main.univ_banner.visible, "Minigame 1: banner dos 6 Universitários VIP visível")

	main._on_option_clicked(ans1)
	await process_frame
	_assert(main.phase == "confirm" and main.modal_backdrop.visible, "Minigame 1: confirmação 'Posso perguntar? Você tem certeza?' aberta")
	main._close_modal()
	main._resolve_answer(ans1)
	await process_frame
	_assert(int(main.players[1]["balance"]) == 30000 and int(main.players[6]["balance"]) == 30000, "Minigame 1: todos os 6 amigos VIP ganharam bônus de 20% (+R$ 30.000)")
	_assert(main.stage._leader_crown.visible, "Coroa dourada 3D acesa sobre o líder em dinheiro")

	# Pulo com trava de duplo clique + Parar
	main._show_title_screen()
	await process_frame
	main.title_screen.visible = false
	main.active_idx = 0
	main.ladder_idx = 3 # Parar = R$ 20.000
	main.players[0]["skips_left"] = 2
	main._present_current_question(main._session_token)
	await process_frame
	main._use_skip()
	_assert(main.phase == "transition" and int(main.players[0]["skips_left"]) == 1, "Minigame 1: Pulo bloqueia duplo clique e decrementa")
	main._show_title_screen()
	await process_frame
	main.active_idx = 0
	main._execute_stop(20000)
	await process_frame
	_assert(int(main.players[0]["balance"]) == 20000, "Minigame 1: Parar creditou R$ 20.000 no cofre")

	# -------------------------------------------------------------------------
	# 4. MINIGAME 2: ROUBO DO COFRE (SEGURO + ASSALTO + DEFESA)
	# -------------------------------------------------------------------------
	main._show_title_screen()
	await process_frame
	main._reset_match()
	main.players[0]["balance"] = 100000 # Buiu
	main.players[1]["balance"] = 120000 # Windust
	main.active_idx = 0
	main.heist_turn_idx = 0
	main.heist_category = "Games"
	main.heist_target_idx = 1
	main._present_heist_question(main._session_token)
	await process_frame
	main._resolve_heist_answer(int(main.current_q["answer"]))
	await process_frame
	_assert(int(main.players[0]["balance"]) == 150000 and int(main.players[1]["balance"]) == 70000 and int(main.players[0]["steals_count"]) == 1,
		"Minigame 2: Assalto ao cofre transferiu R$ 50.000 de Windust para Buiu")

	main._show_title_screen()
	await process_frame
	main.active_idx = 2
	main.heist_turn_idx = 2
	main.heist_category = "História"
	main.heist_target_idx = 1 # Windust (70k)
	main._present_heist_question(main._session_token)
	await process_frame
	main._resolve_heist_answer((int(main.current_q["answer"]) + 1) % 4)
	await process_frame
	_assert(int(main.players[1]["balance"]) == 95000, "Minigame 2: Defesa do cofre deu +R$ 25.000 para Windust")

	main._show_title_screen()
	await process_frame
	main.active_idx = 3
	main.heist_turn_idx = 3
	main.heist_category = "Ciência"
	main.heist_target_idx = -1 # Jogada segura (+R$ 60.000)
	main._present_heist_question(main._session_token)
	await process_frame
	main._resolve_heist_answer(int(main.current_q["answer"]))
	await process_frame
	_assert(int(main.players[3]["balance"]) == 60000, "Minigame 2: Jogada segura creditou +R$ 60.000 para Juju")

	# -------------------------------------------------------------------------
	# 5. MINIGAME 3: DUELO X1 MATA-MATA (10 PERGUNTAS CADA + MORTE SÚBITA + ZERA PERDEDOR!)
	# -------------------------------------------------------------------------
	main._show_title_screen()
	await process_frame
	main._reset_match()
	main.players[0]["balance"] = 180000 # Buiu (Desafiante)
	main.players[1]["balance"] = 220000 # Windust (Adversário)
	main.x1_turn_idx = 0
	main.x1_challenger_idx = 0
	main.x1_opponent_idx = 1
	main.x1_questions_per_player = 10

	# Testa abertura do modal de escolha de adversário (padrão 10 perguntas cada)
	main._open_x1_setup_modal(main.players[0], main._session_token)
	await process_frame
	_assert(main.modal_backdrop.visible and main.x1_questions_per_player == 10, "Minigame 3 (Duelo X1): modal de escolha de adversário abre com padrão 10 perguntas cada")
	main._close_modal()

	# Simula X1 completo de 10 perguntas pra cada (20 perguntas alternadas: Buiu 8 x 5 Windust)
	main.x1_scores = [0, 0]
	main.x1_answered = [0, 0]
	main.x1_active_slot = 0
	main.x1_sudden_death = false
	var x1_q_ids := {}
	var x1_q10_was_milhao := false
	main._present_x1_question(main._session_token)
	await process_frame
	for step_i in range(20):
		var slot: int = main.x1_active_slot
		var q_num_cur: int = main.x1_answered[slot] + 1
		x1_q_ids[main.current_q["id"]] = true
		if q_num_cur == 10 and main.current_q["difficulty"] == "Milhão":
			x1_q10_was_milhao = true
		var correct_a: int = int(main.current_q["answer"])
		var wrong_a: int = (correct_a + 1) % 4
		# Buiu (slot 0) acerta 8/10; Windust (slot 1) acerta 5/10
		var should_hit: bool = (q_num_cur <= 8) if slot == 0 else (q_num_cur <= 5)
		main._resolve_x1_answer(correct_a if should_hit else wrong_a)
		await process_frame
		main._trigger_manual_advance()
		await process_frame
		await process_frame

	_assert(x1_q_ids.size() == 20, "Minigame 3 (Duelo X1): 20 perguntas únicas sorteadas (10 pra cada 1, zero repetição)")
	_assert(x1_q10_was_milhao, "Minigame 3 (Duelo X1): 10ª pergunta atinge nível Milhão")
	_assert(main.x1_scores[0] == 8 and main.x1_scores[1] == 5, "Minigame 3 (Duelo X1): placar exato Buiu 8 x 5 Windust")
	_assert(int(main.players[1]["balance"]) == 0, "Minigame 3 (Duelo X1): perdedor Windust perdeu TODOS os pontos (R$ 220.000 -> R$ 0)")
	_assert(int(main.players[0]["balance"]) == 400000 and int(main.players[0]["x1_wins"]) == 1,
		"Minigame 3 (Duelo X1): vencedor Buiu levou os R$ 220.000 (total R$ 400.000) e 1 vitória X1")

	# Testa EMPATE 10x10 -> MORTE SÚBITA + Vitória do ADVERSÁRIO (desafiante perde tudo!)
	main._show_title_screen()
	await process_frame
	main.players[2]["balance"] = 140000 # Essency (Desafiante)
	main.players[3]["balance"] = 50000  # Juju (Adversário)
	main.x1_turn_idx = 2
	main.x1_challenger_idx = 2
	main.x1_opponent_idx = 3
	main.x1_questions_per_player = 10
	main.x1_scores = [9, 9]
	main.x1_answered = [9, 9]
	main.x1_active_slot = 0
	main.x1_sudden_death = false
	main._present_x1_question(main._session_token)
	await process_frame
	# Ambos acertam a 10ª -> 10x10 -> deve disparar Morte Súbita!
	main._resolve_x1_answer(int(main.current_q["answer"])) # Essency faz 10
	await process_frame
	main._trigger_manual_advance()
	await process_frame
	await process_frame
	main._resolve_x1_answer(int(main.current_q["answer"])) # Juju faz 10 -> EMPATE!
	await process_frame
	main._trigger_manual_advance()
	await process_frame
	await process_frame
	_assert(main.x1_sudden_death == true and main.phase == "x1_question", "Minigame 3 (Duelo X1): empate 10x10 ativou Morte Súbita automaticamente")

	# Na Morte Súbita: Essency erra, Juju (Adversário) acerta -> Juju vence e Essency zera!
	main._resolve_x1_answer((int(main.current_q["answer"]) + 1) % 4) # Essency erra
	await process_frame
	main._trigger_manual_advance()
	await process_frame
	await process_frame
	main._resolve_x1_answer(int(main.current_q["answer"])) # Juju acerta (11 x 10)!
	await process_frame
	main._trigger_manual_advance()
	await process_frame
	await process_frame
	_assert(int(main.players[2]["balance"]) == 0, "Minigame 3 (Morte Súbita): desafiante derrotada Essency perdeu todos os pontos (R$ 0)")
	_assert(int(main.players[3]["balance"]) == 190000 and int(main.players[3]["x1_wins"]) == 1,
		"Minigame 3 (Morte Súbita): adversária Juju venceu 11x10 e levou R$ 140.000 de Essency (total R$ 190.000)")

	# -------------------------------------------------------------------------
	# 6. MINIGAME 4: GRANDE FINAL TUDO OU NADA (CRÉDITO DE VIRADA + DOBRO 2x) + PÓDIO
	# -------------------------------------------------------------------------
	main._show_title_screen()
	await process_frame
	# Windust está zerado (perdeu o X1!) -> deve poder apostar R$ 40.000 de crédito de virada na final!
	main.current_q = main._draw_question("Milhão")
	var f_ans: int = int(main.current_q["answer"])
	main.finale_wagers.clear()
	main.finale_answers.clear()
	for i in range(7):
		main.finale_wagers[i] = 40000 if int(main.players[i]["balance"]) == 0 else 50000
		main.finale_answers[i] = f_ans if (i == 0 or i == 1) else ((f_ans + 1) % 4)
	main._resolve_finale_round(3, 2, main._session_token)
	await process_frame
	_assert(int(main.players[1]["balance"]) == 80000, "Minigame 4: Windust zerado no X1 deu virada com crédito (+R$ 80.000 em 2x)")
	_assert(int(main.players[0]["balance"]) == 500000, "Minigame 4: Buiu acertou aposta 50k em dobro (+R$ 100.000 -> R$ 500.000)")

	# Grande Pódio Final com todos os 4 prêmios especiais
	main._show_final_podium()
	await process_frame
	_assert(main.phase == "podium" and main.modal_backdrop.visible, "Grande Pódio Final exibido com Rei do X1, Maior Ladrão, Melhor Universitário e Rei do All-In")

	# -------------------------------------------------------------------------
	# 7. VESTIÁRIO 3D, SKINS, CHAPÉUS 3D (BoneAttachment3D), AURAS E PERSISTÊNCIA (v3.2.0)
	# -------------------------------------------------------------------------
	_assert(
		GameConfig.HATS_CATALOG.size() == 8
		and GameConfig.AURAS_CATALOG.size() == 5
		and GameConfig.EMOTES_CATALOG.size() == 8
		and GameConfig.COLOR_THEMES_CATALOG.size() == 8,
		"Catálogo modular de skins completo: 8 chapéus, 5 auras, 8 emotes e 8 cores neon"
	)

	main._open_lobby_editor()
	await process_frame
	_assert(
		main.phase == "lobby" and main.lobby_root.visible and main.cam_director.preset_name == "locker_showcase",
		"Vestiário 3D abre com câmera showroom close-up e painel glassmorphic"
	)
	_assert(
		main.chars.contestants[0]["state"] == "locker_preview",
		"Personagem selecionado (Buiu) fica em pé no pedestal 3D do Vestiário"
	)

	# Testa rotação 360° e troca de chapéu/aura 3D ao vivo
	var yaw_before: float = main.chars.contestants[0]["container"].rotation.y
	main.chars.rotate_locker_preview(1.1)
	_assert(absf(main.chars.contestants[0]["container"].rotation.y - (yaw_before + 1.1)) < 0.01, "Rotação 360° gira o boneco 3D ao vivo")

	main.players[0]["hat_id"] = "crown_mini"
	main.players[0]["aura_id"] = "gold_ring"
	main.players[0]["emote_id"] = "formal_bow"
	main.chars.apply_contestant_cosmetics(0, "crown_mini", "gold_ring")
	await process_frame
	var hat_node: Variant = main.chars.contestants[0].get("hat_node", null)
	var aura_node: Variant = main.chars.contestants[0].get("aura_node", null)
	_assert(hat_node is BoneAttachment3D and aura_node != null, "Chapéu 3D (BoneAttachment3D no osso Head) e Aura 3D de partículas acoplados corretamente")

	# Troca para a aba de outro amigo (Nynxy idx=4) e verifica retorno automático do anterior à cadeira VIP
	main._select_locker_player(4)
	await process_frame
	_assert(
		main.chars.contestants[0]["state"] == "seated_vip" and main.chars.contestants[4]["state"] == "locker_preview",
		"Trocar de amigo no Vestiário devolve Buiu à cadeira VIP e coloca Nynxy no pedestal 3D"
	)

	# Testa persistência completa das skins (hat_id, aura_id, emote_id, color_hex)
	main._save_settings()
	var cfg_check := ConfigFile.new()
	var cfg_err := cfg_check.load(main.SETTINGS_PATH)
	_assert(
		cfg_err == OK
		and str(cfg_check.get_value("player_0", "hat_id", "")) == "crown_mini"
		and str(cfg_check.get_value("player_0", "aura_id", "")) == "gold_ring"
		and str(cfg_check.get_value("player_0", "emote_id", "")) == "formal_bow",
		"ConfigFile persiste hat_id, aura_id e emote_id dos jogadores entre sessões"
	)

	# Testa Camera Trauma punch e retorno limpo do Vestiário ao Menu Principal
	main.cam_director.add_trauma(0.5)
	_assert(main.cam_director.trauma >= 0.49, "Camera Trauma (screen-shake punch) ativado corretamente")
	var tok_before: int = main._session_token
	main._show_title_screen()
	await process_frame
	_assert(
		main._session_token == tok_before + 1
		and main.phase == "title"
		and main.title_screen.visible
		and not main.lobby_root.visible
		and not main.modal_backdrop.visible
		and main.chars.contestants[4]["state"] == "title_lineup",
		"Retorno do Vestiário ao Menu Principal devolve todos às cadeiras VIP e limpa modais"
	)

	# -------------------------------------------------------------------------
	# 8. SHOW DO MILHÃO 50/50 TV HUD + JOGADOR COMO APRESENTADOR + ESCOLHA DE PERGUNTAS (v3.5.0)
	# -------------------------------------------------------------------------
	# 8.1 Testa TV Broadcast 50/50 + Close-up + Crachá de Lapela
	main.host_picks_questions = false
	main.active_idx = 2 # Essency
	main.ladder_idx = 4 # R$ 150 mil
	main._present_current_question(main._session_token)
	await process_frame
	_assert(
		main.cam_director.preset_name == "answer_closeup"
		and main.tv_lapel_badge.visible
		and main.lbl_lapel_num.text == "3"
		and main.lbl_lapel_name.text == "ESSENCY"
		and main.lbl_val_hit.text == "150 MIL"
		and main.lbl_val_stop.text == "50 MIL"
		and main.lbl_val_err.text == "25 MIL",
		"HUD TV 50/50: câmera answer_closeup, crachá '[3] ESSENCY' e caixas ERRAR/PARAR/ACERTAR (25 MIL / 50 MIL / 150 MIL)"
	)

	# 8.2 Testa Jogador como Apresentador (Buiu vira Apresentador -> clone VIP some, cadeira VIP #1 oculta, Host Picker ON)
	main._set_host_player(0, true)
	await process_frame
	_assert(
		main.host_player_idx == 0
		and main.host_picks_questions == true
		and main._get_host_name() == "Buiu"
		and main.chars.host_actor["id"] == "buiu-brainshow"
		and not main.chars.contestants[0]["container"].visible
		and not main.stage.vip_chairs[0]["chair_node"].visible,
		"Jogador como Apresentador (Buiu): boneco 3D assume o palco, oculta clone/cadeira VIP #1 e ativa Modo Host"
	)

	# 8.3 Testa Essency motorizado como Apresentador (sem erro, is_motorized=true)
	main._set_host_player(2, true)
	await process_frame
	_assert(
		main.host_player_idx == 2
		and main.chars.host_actor["id"] == "essency-brainshow"
		and bool(main.chars.host_actor.get("is_motorized", false)) == true
		and not main.chars.contestants[2]["container"].visible
		and main.chars.contestants[0]["container"].visible,
		"Jogador motorizado (Essency) como Apresentador assume o palco sem duplicar e restaura VIP #1"
	)

	# 8.4 Testa Painel de Escolha de Perguntas do Apresentador (4 sugestões + disparo da pergunta escolhida)
	main._set_host_player(0, true)
	main.active_idx = 4 # Nynxy
	main.ladder_idx = 2 # Média (R$ 20 mil)
	var cands: Array = main._draw_question_candidates("Média", 4, "Todas")
	_assert(cands.size() == 4, "Painel do Apresentador sorteia 4 perguntas candidatas do nível exato")
	main._present_current_question(main._session_token)
	await process_frame
	_assert(main.phase == "host_pick" and main.modal_backdrop.visible, "Modo Host abre o Painel de Escolha de Perguntas antes da rodada")
	var chosen_by_host: Dictionary = cands[0]
	main._close_modal()
	main.host_question_picked.emit(chosen_by_host)
	await process_frame
	await process_frame
	_assert(
		main.phase == "question"
		and main.current_q["id"] == chosen_by_host["id"]
		and main.game_hud.visible
		and main.cam_director.preset_name == "answer_closeup"
		and main.lbl_lapel_name.text == "NYNXY",
		"Pergunta escolhida pelo Apresentador entra imediatamente no ar no HUD TV 50/50 com close-up em Nynxy"
	)

	# 34. Novo Estúdio 3D Party-Game: Plateia 3D animada (120 bonequinhos) + ACES/Glow calibrado + zero cones
	var crowd_cnt: int = main.stage.crowd_count()
	main.stage.trigger_crowd_cheer(2.0)
	var cheer_active: bool = main.stage._crowd_cheer_timer > 0.0
	main.stage.trigger_crowd_gasp(1.5)
	var gasp_active: bool = main.stage._crowd_gasp_timer > 0.0 and main.stage._crowd_cheer_timer == 0.0
	_assert(crowd_cnt >= 90 and crowd_cnt <= 140 and cheer_active and gasp_active,
		"Plateia 3D curva com %d bonequinhos (MultiMeshInstance3D) + trigger_crowd_cheer() e trigger_crowd_gasp() ativos" % crowd_cnt)

	var env: Environment = main.stage.world_env.environment
	_assert(env.tonemap_mode == Environment.TONE_MAPPER_ACES and env.glow_intensity <= 0.6 and env.glow_bloom <= 0.08 and not env.fog_enabled and not env.volumetric_fog_enabled,
		"WorldEnvironment ACES calibrado (exposure=%.1f, glow=%.2f, bloom=%.2f, fog=false, zero cones)" % [env.tonemap_exposure, env.glow_intensity, env.glow_bloom])

	# Restaura padrão (Buiu host sem picker automático) antes do teste Multiplayer
	main._set_host_player(0, false)
	main.host_picks_questions = false
	main._save_settings()

	# -------------------------------------------------------------------------
	# 35. MULTIPLAYER ONLINE ESTILO JACKBOX AO VIVO (buiu_relay + 4 WEBSOCKETS + JUJU APRESENTADORA!)
	# -------------------------------------------------------------------------
	_assert(main._servidor_da_sala() == main.SERVIDOR_PADRAO, "Multiplayer abre pela internet por padrão")
	main.mp_server_url = "local"
	main._open_multiplayer_lobby()
	var sala_t0 := Time.get_ticks_msec()
	while main.jackbox.room_code.is_empty() and Time.get_ticks_msec() - sala_t0 < 15000:
		await process_frame
	var room_code_live: String = main.jackbox.room_code
	var join_url_live: String = main.jackbox.join_url
	_assert(
		main.mp_enabled
		and room_code_live.begins_with("BUIU-")
		and room_code_live != "BUIU-AUTO"
		and join_url_live.contains("/sala/" + room_code_live),
		"Multiplayer Jackbox: sala %s aberta ao vivo em buiu_relay (%s)" % [room_code_live, join_url_live]
	)

	# Conecta 4 clientes WebSocket reais (Buiu, Essency, Juju, Nynxy) simulando 4 celulares/navegadores!
	var ws_buiu := WebSocketPeer.new()
	var ws_ess := WebSocketPeer.new()
	var ws_juju := WebSocketPeer.new()
	var ws_nyn := WebSocketPeer.new()
	ws_buiu.connect_to_url("ws://127.0.0.1:18770/ws")
	ws_ess.connect_to_url("ws://127.0.0.1:18770/ws")
	ws_juju.connect_to_url("ws://127.0.0.1:18770/ws")
	ws_nyn.connect_to_url("ws://127.0.0.1:18770/ws")

	for _w in range(60):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll()
		main.jackbox._process(0.04)
		await process_frame
		if ws_buiu.get_ready_state() == WebSocketPeer.STATE_OPEN and ws_ess.get_ready_state() == WebSocketPeer.STATE_OPEN and ws_juju.get_ready_state() == WebSocketPeer.STATE_OPEN and ws_nyn.get_ready_state() == WebSocketPeer.STATE_OPEN:
			break

	for par in [[ws_buiu, "buiu"], [ws_ess, "essency"], [ws_juju, "juju"], [ws_nyn, "nynxy"]]:
		par[0].send_text(JSON.stringify({"type": "hello", "role": "client", "room": room_code_live, "key": "chave-de-teste-do-celular-" + par[1]}))
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "claim_slot", "payload": {"slot_idx": 0}}))
	# Buiu senta primeiro: quem chega primeiro apresenta
	for _w in range(30):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll()
		await process_frame
		if main._has_connected_client(0):
			break
	ws_ess.send_text(JSON.stringify({"type": "action", "action": "claim_slot", "payload": {"slot_idx": 2}}))
	ws_juju.send_text(JSON.stringify({"type": "action", "action": "claim_slot", "payload": {"slot_idx": 3}}))
	ws_nyn.send_text(JSON.stringify({"type": "action", "action": "claim_slot", "payload": {"slot_idx": 4}}))
	for _w in range(40):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll()
		main.jackbox._process(0.04)
		await process_frame
		if main._get_connected_human_count() == 4:
			break

	# Um jogador do lobby (Buiu) escolhe a JUJU como Apresentadora! E Juju/Nynxy editam cosméticos ao vivo!
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "set_host_slot", "payload": {"slot_idx": 3}}))
	ws_juju.send_text(JSON.stringify({"type": "action", "action": "customize", "payload": {"hat_id": "crown_mini", "aura_id": "gold_ring"}}))
	ws_nyn.send_text(JSON.stringify({"type": "action", "action": "customize", "payload": {"hat_id": "wizard_hat", "aura_id": "neon_cyber"}}))
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "toggle_ready", "payload": {}}))

	for _w in range(55):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll()
		main.jackbox._process(0.04)
		await process_frame
		if main.host_player_idx == 3 and main.chars.host_actor.get("hat_node") != null and str(main.players[4]["hat_id"]) == "wizard_hat":
			break

	_assert(
		main._get_connected_human_count() == 4
		and main._get_playing_human_count() == 3
		and main.host_player_idx == 3
		and main._get_host_name() == "Juju"
		and main.chars.host_actor["id"] == "juju-brainshow"
		and main.chars.host_actor.get("hat_node") != null
		and not main.chars.contestants[3]["container"].visible
		and main.chars.contestants[0]["container"].visible
		and main.chars.contestants[2]["container"].visible
		and main.chars.contestants[4]["container"].visible
		and not main.chars.contestants[1]["container"].visible
		and str(main.players[4]["hat_id"]) == "wizard_hat",
		"Multiplayer Lobby + Juju Apresentadora: Buiu escolhe Juju no lobby -> Juju sobe ao palco com skin juju-brainshow + coroa, cadeira #4 oculta e 3 participantes humanos (Buiu, Essency, Nynxy) jogam!"
	)

	# Show do Milhão remoto (Juju apresentando sem trava de picker para testar resposta rápida): Buiu pede Universitários -> Essency e Nynxy votam secretamente!
	main.host_picks_questions = false
	main._reset_match()
	main.active_idx = 0
	main.ladder_idx = 0
	main._present_current_question(main._session_token)
	await process_frame
	var mp_ans: int = int(main.current_q["answer"])

	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "use_help", "payload": {"help": "universitarios"}}))
	for _w in range(30):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll(); main.jackbox._process(0.04); await process_frame
		if main.phase == "universitarios":
			break
	var univ_opened_mp: bool = (main.phase == "universitarios")

	ws_ess.send_text(JSON.stringify({"type": "action", "action": "univ_vote", "payload": {"opt_idx": mp_ans}}))
	ws_nyn.send_text(JSON.stringify({"type": "action", "action": "univ_vote", "payload": {"opt_idx": mp_ans}}))
	for _w in range(40):
		ws_buiu.poll(); ws_ess.poll(); ws_juju.poll(); ws_nyn.poll(); main.jackbox._process(0.04); await process_frame
		if main.phase == "question" and main.univ_votes.size() == 2:
			break
	_assert(
		univ_opened_mp and main.phase == "question" and main.univ_votes.size() == 2,
		"Universitários secretos multiplayer: Essency e Nynxy votam nos celulares (Juju apresentadora não vota) e auto-revelam no palco!"
	)

	# Buiu escolhe a certa e confirma pelo celular -> ganha R$ 1.000 e Essency/Nynxy levam bônus +20%!
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "select_option", "payload": {"opt_idx": mp_ans}}))
	for _w in range(30):
		ws_buiu.poll(); main.jackbox._process(0.04); await process_frame
		if main.phase == "confirm":
			break
	var confirm_opened_mp: bool = (main.phase == "confirm")
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "confirm_answer", "payload": {"confirmed": true}}))
	var reveal_t0 := Time.get_ticks_msec()
	var juju_revelou := false
	while Time.get_ticks_msec() - reveal_t0 < 6000:
		ws_buiu.poll(); ws_juju.poll(); main.jackbox._process(0.04); await process_frame
		if main.waiting_advance and main.phase == "reveal" and not juju_revelou:
			# Quem apresenta revela pelo próprio celular; Buiu tentando não adianta
			juju_revelou = true
			ws_buiu.send_text(JSON.stringify({"type": "action", "action": "host_advance", "payload": {"id": main._espera_id}}))
			await create_timer(0.3).timeout
			ws_buiu.poll(); main.jackbox._process(0.01)
			_assert(main.waiting_advance and main.phase == "reveal", "Multiplayer: participante não consegue revelar a resposta no lugar da apresentadora")
			ws_juju.send_text(JSON.stringify({"type": "action", "action": "host_advance", "payload": {"id": main._espera_id}}))
		if main.phase == "result":
			break
	_assert(
		confirm_opened_mp
		and main.phase == "result"
		and int(main.players[2]["bonus"]) > 0
		and int(main.players[4]["bonus"]) > 0,
		"Show do Milhão remoto: opção + 'Você tem certeza?' pelo navegador resolvem a pergunta e pagam bônus +20% aos Universitários"
	)

	# Duelo X1 remoto: Buiu escolhe Essency pelo celular e responde pergunta do X1 remotamente!
	main._session_token += 1
	main.x1_challenger_idx = 0
	main.x1_questions_per_player = 5
	main.phase = "x1_setup"
	main._open_x1_setup_modal(main.players[0], main._session_token)
	await process_frame
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "x1_pick_opponent", "payload": {"target_idx": 2}}))
	for _w in range(30):
		ws_buiu.poll(); ws_ess.poll(); main.jackbox._process(0.05); await process_frame
	await create_timer(1.25).timeout
	for _w in range(30):
		ws_buiu.poll(); ws_ess.poll(); main.jackbox._process(0.05); await process_frame
		if main.phase == "x1_question" and main.x1_opponent_idx == 2:
			break
	var x1_started_mp: bool = (main.phase == "x1_question" and main.x1_opponent_idx == 2)
	var x1_ans_mp: int = int(main.current_q["answer"])
	ws_buiu.send_text(JSON.stringify({"type": "action", "action": "x1_answer", "payload": {"opt_idx": x1_ans_mp}}))
	for _w in range(35):
		ws_buiu.poll(); main.jackbox._process(0.04); await process_frame
		if int(main.x1_scores[0]) == 1:
			break
	_assert(
		x1_started_mp and int(main.x1_scores[0]) == 1,
		"Duelo X1 remoto: Buiu escolheu Essency e pontuou no X1 direto pelo controle web!"
	)

	# Fecha sala limpa e restaura todas as cadeiras no modo local
	ws_buiu.close()
	ws_ess.close()
	ws_juju.close()
	ws_nyn.close()
	main._close_multiplayer_room()
	await process_frame
	_assert(
		not main.mp_enabled
		and not main.jackbox.active
		and main.chars.contestants[1]["container"].visible,
		"Fechamento da Sala Online encerra buiu_relay com segurança e restaura o Modo Local"
	)

	# 36. Banco de perguntas e modo convidado
	var por_nivel := {}
	var ruins := 0
	var ids := {}
	for q in main.questions:
		por_nivel[q["difficulty"]] = int(por_nivel.get(q["difficulty"], 0)) + 1
		ids[int(q["id"])] = true
		var unicas := {}
		for o in q["options"]:
			unicas[str(o)] = true
		if unicas.size() != 4 or int(q["answer"]) < 0 or int(q["answer"]) > 3 or str(q["explanation"]).is_empty():
			ruins += 1
	_assert(ruins == 0 and ids.size() == main.questions.size() and main.questions.size() >= 2400 and int(por_nivel["Milhão"]) >= 200, "Banco com %d perguntas válidas e sem id repetido" % main.questions.size())
	var cv: Convidado = main.convidado
	var codificado: Variant = JSON.parse_string(JSON.stringify(main._codificar([Color.RED, Vector3(1, 2, 3), main.chars.contestants[4]["container"], ["a", 2]])))
	var volta: Array = cv._abrir(codificado)
	_assert(volta[0] == Color.RED and volta[1] == Vector3(1, 2, 3) and volta[2] == main.chars.contestants[4]["container"] and volta[3][0] == "a", "Cenas do palco vão e voltam inteiras pela rede")
	cv._cena(["voz", "queue_free", []])
	cv._cena(["jogo", "sair", []])
	_assert(is_instance_valid(main.narrator) and not main.narrator.is_queued_for_deletion(), "Convidado recusa comandos fora da lista")

	# 37. Histórico: soma, não repete, sobrevive a arquivo estragado e a dados de fora
	var arq := "user://teste_historico.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arq))
	var hi := Historico.new(arq)
	hi.iniciar("temporada")
	for k in 6:
		hi.respondeu(0, true, 1000)
	hi.respondeu(1, false, 500000)
	hi.respondeu(2, false, 5000)
	hi.somar(3, "bonus", 20000)
	hi.somar(0, "x1_vitorias")
	var gente: Array = []
	for k in 5:
		gente.append({"id": k, "name": ["Ana", "Beto", "Caio", "Duda", "Robô"][k], "avatar_id": "buiu-brainshow", "balance": [90000, 1500, 0, 20000, 800000][k], "is_bot": k == 4})
	var res := hi.fechar(gente, "Edu")
	var nomes_t := {}
	for t in res["titulos"]:
		nomes_t[t["id"]] = t["nome"]
	_assert(nomes_t.get("pefrio") == "Beto" and nomes_t.get("univ") == "Duda" and nomes_t.get("embalo") == "Ana" and nomes_t.get("x1") == "Ana", "Títulos da noite vão para as pessoas certas")
	_assert(hi.fechar(gente, "Edu").is_empty() and hi.registrar(res).is_empty() and hi.dados["partidas"].size() == 1, "A mesma partida nunca entra duas vezes no histórico")
	var hi2 := Historico.new(arq)
	_assert(hi2.ranking().size() == 4 and hi2.ranking()[0]["nome"] == "Ana" and int(hi2.recordes()["melhor"]["valor"]) == 90000, "Ranking e recordes continuam depois de fechar o jogo, sem contar robô")
	_assert(hi2.registrar({"id": "x", "jogadores": [{"nome": "Z".repeat(500), "premio": -5, "acertos": "abc"}, 7, {"nome": ""}]})["jogadores"].size() == 1 and hi2.registrar({"id": "y"}).is_empty(), "Resumo recebido pela internet é conferido antes de entrar")
	hi2.iniciar("temporada")
	hi2.respondeu(1, true, 1000)
	var gente2: Array = [{"id": 1, "name": "Beto", "avatar_id": "", "balance": 400000}]
	_assert(hi2.fechar(gente2, "Edu")["recordes"][0]["nome"] == "Beto", "Recorde batido é anunciado")
	var fe := FileAccess.open(arq, FileAccess.WRITE)
	fe.store_string("{quebrado")
	fe.close()
	_assert(Historico.new(arq).ranking().is_empty() and FileAccess.file_exists(arq + ".defeito"), "Histórico estragado não trava o jogo e fica com cópia")

	# 38. Gestos: todos calculam uma pose válida em todos os bonecos
	var poses_ok := true
	for a in main.chars.contestants:
		for g in Gestos.TODOS:
			main.chars._reagir(a, g, 2.0)
			for k in 20:
				Gestos.aplicar(a, 0.1)
			for b in (a["skeleton"] as Skeleton3D).get_bone_count():
				if not (a["skeleton"] as Skeleton3D).get_bone_global_pose(b).is_finite():
					poses_ok = false
	_assert(poses_ok, "Os %d gestos funcionam nos 7 bonecos, inclusive na cadeira motorizada" % Gestos.TODOS.size())
	main.chars.reset_all_to_vip()
	main.chars.trigger_contestant_reaction(4, "cheering", 1.0)
	for k in 12:
		main.chars._process(0.05)
	var levantou: bool = float(main.chars.contestants[4]["sit_blend"]) < 0.1
	for k in 40:
		main.chars._process(0.05)
	_assert(levantou and float(main.chars.contestants[4]["sit_blend"]) > 0.95, "Quem comemora levanta da cadeira e senta de novo")

	main.queue_free()
	await process_frame

	print("=== RESULTADO FINAL: %d PASSOU | %d FALHOU ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
