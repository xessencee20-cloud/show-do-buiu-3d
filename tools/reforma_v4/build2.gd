extends SceneTree
# monta os bonecos refeitos e renderiza 4 angulos; uso: -- save|view nomes
func _initialize(): call_deferred("go")
func rd(n,k):return FileAccess.get_file_as_bytes("/tmp/r2/u/%s.%s"%[n,k])
func build(n):
	var m=load("res://assets/models/contestants/%s-custom.glb"%n).instantiate();root.add_child(m)
	var x=m.find_children("*","MeshInstance3D",true,false)[0]
	var fv=rd(n,"fv").to_float32_array();var fn=rd(n,"fn").to_float32_array();var fu=rd(n,"fu").to_float32_array()
	var V=PackedVector3Array();var NN=PackedVector3Array();var UU=PackedVector2Array();var c=fv.size()/3
	V.resize(c);NN.resize(c);UU.resize(c)
	for i in c:
		V[i]=Vector3(fv[i*3],fv[i*3+1],fv[i*3+2]);NN[i]=Vector3(fn[i*3],fn[i*3+1],fn[i*3+2]);UU[i]=Vector2(fu[i*2],fu[i*2+1])
	var a=[];a.resize(Mesh.ARRAY_MAX);a[0]=V;a[1]=NN;a[4]=UU;a[12]=rd(n,"fi").to_int32_array()
	if n!="essency":a[10]=rd(n,"fb").to_int32_array();a[11]=rd(n,"fw").to_float32_array()
	var im=ImporterMesh.new();im.add_surface(Mesh.PRIMITIVE_TRIANGLES,a);
	var me=im.get_mesh()
	var mt=StandardMaterial3D.new();mt.resource_name="BonecoVinil";mt.roughness=.55;mt.metallic_specular=.35
	me.surface_set_material(0,mt);x.mesh=me
	return [m,x,mt]
func mt_fix(m,n):m.albedo_texture=load("res://assets/characters/%s.jpg"%n)
func go():
	ProjectSettings.load_resource_pack("/tmp/assets/patch.pck",false)
	var ar=OS.get_cmdline_user_args();var ns=ar.slice(1)
	root.size=Vector2i(1500,760);root.msaa_3d=2
	var w=Node3D.new();root.add_child(w)
	var e=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=1;e.environment.background_color=Color(.3,.32,.37);e.environment.ambient_light_source=2;e.environment.ambient_light_color=Color.WHITE;e.environment.ambient_light_energy=.4;w.add_child(e)
	var l=DirectionalLight3D.new();l.rotation=Vector3(-.6,.5,0);l.light_energy=.7;w.add_child(l)
	var l2=DirectionalLight3D.new();l2.rotation=Vector3(-.3,-1.2,0);l2.light_energy=.25;w.add_child(l2)
	var cam=Camera3D.new();w.add_child(cam);cam.projection=1;cam.size=1.95;cam.position=Vector3(0,.9,6);cam.look_at(Vector3(0,.9,0))
	for n in ns:
		var b=build(n);var m=b[0]
		if ar[0]=="save":
			mt_fix(b[2],n)
			root.remove_child(m)
			for c in m.find_children("*","",true,false):c.owner=m
			m.scene_file_path="";m.name=n.capitalize()
			var ps=PackedScene.new();ps.pack(m);print(n," pack ",ResourceSaver.save(ps,"/tmp/proj2/assets/characters/%s.scn"%n,ResourceSaver.FLAG_COMPRESS))
			continue
		var img=Image.load_from_file("/tmp/r2/u/%s.png"%n);img.generate_mipmaps();b[2].albedo_texture=ImageTexture.create_from_image(img)
		root.remove_child(m);var hs=[]
		for k in 4:
			var h=Node3D.new();w.add_child(h);h.add_child(m.duplicate());hs.append(h);h.position.x=(k-1.5)*.95;h.rotation.y=[.0,.75,2.5,PI][k]
		for k in 4:await process_frame
		root.get_texture().get_image().save_png("/tmp/r2/p_%s.png"%n)
		for h in hs:h.free()
		m.free()
	quit()
