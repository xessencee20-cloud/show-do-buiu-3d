extends SceneTree
func _initialize(): call_deferred("go")
func go():
	Engine.time_scale=12.0
	var m=load("res://scenes/Main.tscn").instantiate();root.add_child(m);await process_frame
	m.narrator.set_muted(true)
	for p in m.players:p["is_bot"]=true
	var seen={};var last="";var t0=Time.get_ticks_msec();var q=0
	m.x1_questions_per_player=10
	m._start_season(false)
	while Time.get_ticks_msec()-t0<230000:
		await process_frame
		if m.phase!=last:
			last=m.phase;seen[last]=int(seen.get(last,0))+1
		if m.waiting_advance:m._trigger_manual_advance()
		if m.phase=="podium":break
	print("fases ",seen);print("fim ",m.phase," minigame ",m.current_minigame," saldos ",m.players.map(func(p):return [p["name"],p["balance"],p["correct_count"],p["x1_wins"]]))
	await process_frame
	m._show_title_screen();await process_frame;print("volta ao menu ",m.phase)
	quit()
