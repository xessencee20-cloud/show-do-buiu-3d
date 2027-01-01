extends SceneTree
# -- saida nome...   (4 angulos por boneco)
func _initialize():call_deferred("go")
func rd(n,k):return FileAccess.get_file_as_bytes("/tmp/f5/out/%s.%s"%[n,k])
func mesh(n):
	var v=rd(n,"v").to_float32_array();var nn=rd(n,"n").to_float32_array();var u=rd(n,"u").to_float32_array();var a=[];a.resize(13);var c=v.size()/3
	var V=PackedVector3Array();var N=PackedVector3Array();var U=PackedVector2Array();V.resize(c);N.resize(c);U.resize(c)
	for i in c:V[i]=Vector3(v[i*3],v[i*3+1],v[i*3+2]);N[i]=Vector3(nn[i*3],nn[i*3+1],nn[i*3+2]);U[i]=Vector2(u[i*2],u[i*2+1])
	a[0]=V;a[1]=N;a[4]=U;a[12]=rd(n,"i").to_int32_array();var m=ArrayMesh.new();m.add_surface_from_arrays(3,a)
	var t=StandardMaterial3D.new();var im=Image.load_from_file("/tmp/f5/o_%s.png"%n);im.generate_mipmaps();t.albedo_texture=ImageTexture.create_from_image(im);t.roughness=.8;t.metallic_specular=.3;t.texture_filter=5
	m.surface_set_material(0,t);return m
func go():
	var ar=OS.get_cmdline_user_args();var ns=ar.slice(1);root.mode=0;root.size=Vector2i(1800,620*ns.size());root.msaa_3d=2
	var w=Node3D.new();root.add_child(w);var e=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=1;e.environment.background_color=Color(.25,.28,.36);e.environment.ambient_light_source=2;e.environment.ambient_light_color=Color.WHITE;e.environment.ambient_light_energy=.55;w.add_child(e)
	for r in [[-.6,.5,.7],[-.3,-1.3,.25]]:
		var l=DirectionalLight3D.new();l.rotation=Vector3(r[0],r[1],0);l.light_energy=r[2];w.add_child(l)
	var cam=Camera3D.new();w.add_child(cam);cam.projection=1;cam.size=1.62*ns.size();cam.position=Vector3(0,.78-1.62*(ns.size()-1)*.5,9)
	for j in ns.size():
		var m=mesh(ns[j])
		for k in 5:
			var x=MeshInstance3D.new();x.mesh=m;w.add_child(x);x.position=Vector3((k-2)*.93,-1.62*j,0);x.rotation.y=[0.,.7,1.5708,2.5,PI][k]
	for i in 4:await process_frame
	root.get_texture().get_image().save_png(ar[0]);quit()
