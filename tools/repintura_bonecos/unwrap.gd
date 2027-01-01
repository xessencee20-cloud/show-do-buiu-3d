extends SceneTree
func _initialize(): call_deferred("go")
func go():
	for n in ["buiu","windust","essency","juju","nynxy","remix","fainho"]:
		var m=load("res://assets/models/contestants/%s-brainshow.glb"%n).instantiate();root.add_child(m)
		var x=m.find_children("*","MeshInstance3D",true,false)[0]
		var src=x.mesh.surface_get_arrays(0)
		var am=ArrayMesh.new();am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
		var t=Time.get_ticks_msec()
		var err=am.lightmap_unwrap(Transform3D.IDENTITY,0.0012)
		var a=am.surface_get_arrays(0)
		print(n," err ",err," ",Time.get_ticks_msec()-t,"ms verts ",a[0].size()," hint ",am.lightmap_size_hint)
		for k in [[0,"v"],[1,"n"],[4,"uv"],[5,"uv2"],[12,"i"],[10,"b"],[11,"w"]]:
			if a[k[0]]==null:continue
			var f=FileAccess.open("/tmp/t/u/%s.%s"%[n,k[1]],FileAccess.WRITE);f.store_buffer(a[k[0]].to_byte_array())
		m.free()
	quit()
