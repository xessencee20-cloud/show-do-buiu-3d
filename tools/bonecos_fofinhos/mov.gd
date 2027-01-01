extends SceneTree
func _initialize():call_deferred("go")
func fr(n):
	RenderingServer.render_loop_enabled=false
	for i in n:await process_frame
	RenderingServer.render_loop_enabled=true
	for i in 4:await process_frame
func go():
	var m=load("res://scenes/Main.tscn").instantiate();root.add_child(m);await process_frame
	root.mode=0;root.size=Vector2i(1600,900);m.narrator.set_muted(true);m._show_title_screen();m.title_screen.visible=false
	var n=0;var tot=0
	RenderingServer.render_loop_enabled=false
	for i in 900:
		await process_frame
		for a in m.chars.contestants:n+=int(a.get("blink_v",0));tot+=1
	print("olhos fechados ",100.0*n/tot,"%")
	var out=Image.create(1600,1800,false,Image.FORMAT_RGB8);var k=0
	for an in ["happy_walk","cheering","clapping","defeated"]:
		for a in m.chars.contestants:m.chars.play_actor_anim(a,an,0.05)
		m.chars.play_actor_anim(m.chars.host_actor,an,0.05);m.chars.host_actor["is_talking"]=true
		await fr(22);var im=root.get_texture().get_image();im.convert(Image.FORMAT_RGB8);im=im.get_region(Rect2i(560,360,1040,400));im.resize(1600,615);
		out.blit_rect(im,Rect2i(0,80,1600,450),Vector2i(0,k*450));k+=1
	out.save_png("/tmp/f5/mov.png");quit()
