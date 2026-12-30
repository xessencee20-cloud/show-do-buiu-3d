extends SceneTree

## Suíte automatizada de testes End-to-End do SHOW DO BUIU 3D v3.0.0 (Edição Steam PC).
## Verifica: Tela Inicial Steam, 7 participantes oficiais (Buiu, Windust, Essency, Juju, Nynxy, Remix, Fainho),
## 1.237 perguntas em 4 níveis progressivos (Fácil -> Média -> Difícil -> Milhão), 7 cadeiras VIP + pose sentada 90°,
## Coroa 3D do líder, Minigame 1 (6 Universitários + 20% bônus), Minigame 2 (Roubo do Cofre + Defesa),
## Minigame 3 (Tudo ou Nada 2x + Crédito de Virada), Grande Pódio e guarda de retorno ao Menu!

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
	print("=== SHOW DO BUIU 3D v3.0.0 — SUÍTE DE TESTES AUTOMATIZADOS ===")
	var packed: PackedScene = load("res://scenes/Main.tscn")
	_assert(packed != null, "Main.tscn carrega corretamente")

	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	main.narrator.set_muted(true)

	# 1. Tela inicial Steam + 7 participantes oficiais + banco 4 níveis
	_assert(main.phase == "title" and main.title_screen.visible, "Tela inicial estilo Steam PC ativa ao abrir")
	_assert(main.players.size() == 7, "Exatamente 7 participantes oficiais carregados")
	var expected_names := ["Buiu", "Windust", "Essency", "Juju", "Nynxy", "Remix", "Fainho"]
	var names_ok := true
	for i in range(7):
		if main.players[i]["name"] != expected_names[i]:
			names_ok = false
	_assert(names_ok, "Nomes oficiais corretos: Buiu, Windust, Essency, Juju, Nynxy, Remix e Fainho")

	_assert(main.questions.size() >= 1230, "Banco expandido carregado (%d perguntas PT-BR)" % main.questions.size())
	var q_facil: Dictionary = main._draw_question("Fácil")
	var q_media: Dictionary = main._draw_question("Média")
	var q_dificil: Dictionary = main._draw_question("Difícil")
	var q_milhao: Dictionary = main._draw_question("Milhão")
	_assert(q_facil["difficulty"] == "Fácil" and q_media["difficulty"] == "Média" and q_dificil["difficulty"] == "Difícil" and q_milhao["difficulty"] == "Milhão", "Progressão real de 4 níveis (Fácil -> Média -> Difícil -> Milhão) funcionando")
	_assert(not str(q_facil["question"]).contains("(a)") and not str(q_dificil["question"]).contains("(a)"), "Texto das perguntas limpo de artefatos robóticos '(a)'")

	# 2. Personagens 3D, 7 cadeiras VIP, escala real, 10 animações Mixamo e pose sentada 90°
	var h: Dictionary = main.chars.host_actor
	var h_ap: AnimationPlayer = h["anim_player"]
	_assert(h_ap.get_animation_list().size() == 10, "Apresentador 3D possui todas as 10 animações Mixamo")
	_assert(main.stage.vip_chairs.size() == 7 and main.chars.contestants.size() == 7, "7 cadeiras VIP e 7 bonecos 3D instanciados")

	var all_seated_ok := true
	for c in main.chars.contestants:
		var skel: Skeleton3D = c["skeleton"]
		var b: Dictionary = c["bones"]
		var hips_y: float = (skel.global_transform * skel.get_bone_global_pose(b["hips"]).origin).y
		var knee_y: float = (skel.global_transform * skel.get_bone_global_pose(b["l_leg"]).origin).y
		var seat_top: float = main.stage.vip_chairs[c["index"]]["seat_anchor"].y + main.stage.VIP_CHAIR_HEIGHT
		if absf(hips_y - (seat_top + 0.04)) > 0.14 or absf(knee_y - hips_y) > 0.14:
			all_seated_ok = false
	_assert(all_seated_ok, "Todos os 7 participantes sentados corretamente sobre as cadeiras VIP (joelhos 90°)")

	# Testa troca para avatar extra do catálogo de 9 avatares (Rafaela)
	main.chars.swap_contestant_avatar(4, "rafaela-iglesias")
	await process_frame
	_assert(main.chars.contestants[4]["skeleton"] != null, "Troca de avatar extra do catálogo (9 avatares Storybook 3D) funciona")

	# 3. Vozes HD verificadas + migração automática de vozes antigas mortas
	main.narrator.set_voice("pt-BR-FabioNeural")
	_assert(main.narrator.voice_id == "pt-BR-ThalitaMultilingualNeural", "Voz morta (Fabio) migra automaticamente para Thalita HD (zero fallback robótico)")

	# 4. MINIGAME 1: Show do Buiu — Progressão + 6 Universitários (20% bônus) + Confirmação + Coroa 3D
	main.title_screen.visible = false
	main.active_idx = 0
	main.ladder_idx = 4 # R$ 150.000 (Nível Difícil! Bônus 20% = R$ 30.000!)
	main._present_current_question(main._session_token)
	await process_frame
	_assert(main.phase == "question" and main.current_q["difficulty"] == "Difícil", "Minigame 1 degrau 5 (R$ 150 mil) puxa pergunta nível Difícil")

	var ans1: int = int(main.current_q["answer"])
	main.univ_votes.clear()
	for idx in range(1, 7):
		main.univ_votes.append({"player_idx": idx, "opt_idx": ans1})
	main.players[0]["used_univ"] = true
	main._render_question_hud()
	_assert(main.univ_banner.visible, "Banner dos 6 amigos Universitários visível")

	main._on_option_clicked(ans1)
	await process_frame
	_assert(main.phase == "confirm" and main.modal_backdrop.visible, "Confirmação oficial 'Posso perguntar? Você tem certeza?' ativa")
	main._close_modal()
	main._resolve_answer(ans1)
	await process_frame
	_assert(int(main.players[1]["balance"]) == 30000 and int(main.players[6]["balance"]) == 30000, "Todos os 6 amigos VIP receberam bônus de 20% (+R$ 30.000)")
	_assert(main.stage._leader_crown.visible, "Coroa dourada 3D acendeu automaticamente sobre o líder em dinheiro")

	# 5. MINIGAME 2: Roubo do Cofre (Assalto + Defesa)
	main._show_title_screen()
	await process_frame
	main._reset_match()
	main.players[0]["balance"] = 100000 # Buiu
	main.players[1]["balance"] = 120000 # Windust (vítima)
	main.active_idx = 0
	main.heist_turn_idx = 0
	main.heist_category = "Games"
	main.heist_target_idx = 1
	main._present_heist_question(main._session_token)
	await process_frame
	_assert(main.phase == "heist_question" and main.game_hud.visible, "Minigame 2 (Roubo do Cofre) apresenta pergunta na categoria escolhida")

	var h_ans: int = int(main.current_q["answer"])
	main._resolve_heist_answer(h_ans)
	await process_frame
	_assert(int(main.players[0]["balance"]) == 150000 and int(main.players[1]["balance"]) == 70000 and int(main.players[0]["steals_count"]) == 1, "Roubo bem-sucedido transferiu R$ 50.000 de Windust para Buiu!")

	# Testa falha no roubo -> vítima ganha +R$ 25.000 de defesa!
	main._show_title_screen()
	await process_frame
	main.active_idx = 2
	main.heist_turn_idx = 2
	main.heist_category = "Ciência"
	main.heist_target_idx = 1 # Windust estava com 70.000
	main._present_heist_question(main._session_token)
	await process_frame
	var wrong_opt: int = (int(main.current_q["answer"]) + 1) % 4
	main._resolve_heist_answer(wrong_opt)
	await process_frame
	_assert(int(main.players[1]["balance"]) == 95000, "Falha no roubo deu +R$ 25.000 de bônus de defesa para Windust")

	# 6. MINIGAME 3: Grande Final Tudo ou Nada (Rodada 3 DOBRO 2x + Crédito de Virada)
	main._show_title_screen()
	await process_frame
	main.players[0]["balance"] = 150000 # Buiu
	main.players[6]["balance"] = 0      # Fainho zerado -> deve receber crédito de R$ 40.000 para apostar!
	main.current_q = main._draw_question("Milhão")
	var f_ans: int = int(main.current_q["answer"])
	main.finale_wagers.clear()
	main.finale_answers.clear()
	for i in range(7):
		main.finale_wagers[i] = 40000 if i == 6 else 50000
		main.finale_answers[i] = f_ans if (i == 0 or i == 6) else ((f_ans + 1) % 4)
	main._resolve_finale_round(3, 2, main._session_token)
	await process_frame
	_assert(int(main.players[0]["balance"]) == 250000, "Minigame 3 Rodada 3 (2x) somou +R$ 100.000 para Buiu (aposta 50k x2)")
	_assert(int(main.players[6]["balance"]) == 80000, "Minigame 3 deu crédito de virada para Fainho zerado (+R$ 80.000 em 2x)")

	# 7. Grande Pódio Final + Guarda de retorno ao Menu
	main._show_final_podium()
	await process_frame
	_assert(main.phase == "podium" and main.modal_backdrop.visible, "Grande Pódio Final da Temporada exibido com prêmios estilo Brain Show")

	var tok_before: int = main._session_token
	main._show_title_screen()
	await process_frame
	_assert(main._session_token == tok_before + 1 and main.phase == "title" and main.title_screen.visible and not main.modal_backdrop.visible, "Retorno ao Menu Principal cancela coroutines e limpa HUD/Modais")

	main.queue_free()
	await process_frame

	print("=== RESULTADO FINAL: %d PASSOU | %d FALHOU ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
