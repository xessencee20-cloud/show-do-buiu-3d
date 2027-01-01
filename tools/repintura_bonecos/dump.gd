extends SceneTree
func _initialize(): call_deferred("go")
func go():
	DirAccess.make_dir_absolute("/tmp/t/d")
	for n in ["buiu","windust","essency","juju","nynxy","remix","fainho"]:
		var m=load("res://assets/models/contestants/%s-brainshow.glb"%n).instantiate();root.add_child(m)
		var x=m.find_children("*","MeshInstance3D",true,false)[0]
		print(n," ",x.global_transform," surf ",x.mesh.get_surface_count()," ",x.get_path()," col ",x.mesh.surface_get_arrays(0)[3]!=null)
		var a=x.mesh.surface_get_arrays(0)
		for k in [[0,"v"],[1,"n"],[4,"uv"],[12,"i"],[10,"b"],[11,"w"]]:
			if a[k[0]]==null:continue
			var f=FileAccess.open("/tmp/t/d/%s.%s"%[n,k[1]],FileAccess.WRITE);f.store_buffer(a[k[0]].to_byte_array())
		var sk=m.find_children("*","Skeleton3D",true,false)
		if sk.size():print("  binds ",range(x.skin.get_bind_count()).map(func(q):return [x.skin.get_bind_bone(q),x.skin.get_bind_name(q)]).slice(0,4))
		var t=x.mesh.surface_get_material(0).albedo_texture.get_image();t.decompress();t.convert(Image.FORMAT_RGB8);t.save_png("/tmp/t/d/%s.png"%n)
	quit()
