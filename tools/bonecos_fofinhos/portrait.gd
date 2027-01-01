extends SceneTree
func _initialize(): call_deferred("go")
func go():
	root.size=Vector2i(600,800);root.msaa_3d=3
	var w=Node3D.new();root.add_child(w)
	var e=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=1;e.environment.background_color=Color("#101a40");e.environment.ambient_light_source=2;e.environment.ambient_light_color=Color("#8fa4e8");e.environment.ambient_light_energy=.55;e.environment.tonemap_mode=3;w.add_child(e)
	for d in [[Vector3(-.5,.55,0),Color("#fff0dc"),.95],[Vector3(-.2,-1.1,0),Color("#8fb0ff"),.5],[Vector3(-.5,2.6,0),Color("#ffc46b"),1.1],[Vector3(-.5,-2.5,0),Color("#5b8cff"),1.1]]:
		var l=DirectionalLight3D.new();l.rotation=d[0];l.light_color=d[1];l.light_energy=d[2];w.add_child(l)
	var q=MeshInstance3D.new();var qm=QuadMesh.new();qm.size=Vector2(4,4);q.mesh=qm;var sm=ShaderMaterial.new();sm.shader=Shader.new();sm.shader.code="shader_type spatial;render_mode unshaded;uniform vec3 c:source_color;void fragment(){float d=length((UV-vec2(.5,.42))*vec2(3.2,2.4));ALBEDO=mix(c*.75,vec3(.012,.02,.07),smoothstep(0.,1.1,d));}";q.material_override=sm;q.position=Vector3(0,1.0,-1.2);w.add_child(q)
	var cam=Camera3D.new();w.add_child(cam);cam.fov=17
	for n in [["buiu","#d62b36",1.02],["windust","#b06a1f",1.02],["essency","#c93a86",.98],["juju","#2f7fd6",1.04],["nynxy","#7a5bd6",1.04],["remix","#27a35a",1.02],["fainho","#d65a70",1.00]]:
		var m=load("res://assets/characters/%s.scn"%n[0]).instantiate();w.add_child(m);m.rotation.y=.22
		var x=m.find_children("*","MeshInstance3D",true,false)[0];var mt=x.mesh.surface_get_material(0).duplicate();mt.roughness=.66;mt.metallic_specular=.35;mt.rim_enabled=true;mt.rim=.15;x.material_override=mt
		var sk=m.find_children("*","Skeleton3D",true,false)
		if sk.size():
			sk=sk[0]
			for d in [["LeftArm",10],["RightArm",-10]]:
				var b=sk.find_bone("mixamorig_"+d[0]);var pa=sk.get_bone_parent(b);var tg=Basis(Vector3(0,-1,0),deg_to_rad(d[1]))*sk.get_bone_global_rest(b).basis
				sk.set_bone_pose_rotation(b,(sk.get_bone_global_rest(pa).basis.inverse()*tg).get_rotation_quaternion())
		sm.set_shader_parameter("c",Color(n[1]));cam.position=Vector3(0,n[2]+.04,3.75);cam.look_at(Vector3(0,n[2]+.0,0))
		for i in 4:await process_frame
		root.get_texture().get_image().save_jpg("/tmp/f5/port_%s.jpg"%n[0],.93);m.free()
	quit()
