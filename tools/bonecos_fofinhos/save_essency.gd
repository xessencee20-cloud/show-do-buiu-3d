extends SceneTree
# monta essency.scn com esqueleto (corpo animado, cadeira rígida). Uso: -- pasta_out saida.scn
func _initialize():
	var a_:=OS.get_cmdline_user_args();var D:=a_[0]+"/essencyc."
	var v:=FileAccess.get_file_as_bytes(D+"v").to_float32_array();var nn:=FileAccess.get_file_as_bytes(D+"n").to_float32_array();var u:=FileAccess.get_file_as_bytes(D+"u").to_float32_array()
	var c:=v.size()/3;var V:=PackedVector3Array();var N:=PackedVector3Array();var U:=PackedVector2Array();V.resize(c);N.resize(c);U.resize(c)
	for i in c:
		V[i]=Vector3(v[i*3],v[i*3+1],v[i*3+2]);N[i]=Vector3(nn[i*3],nn[i*3+1],nn[i*3+2]);U[i]=Vector2(u[i*2],u[i*2+1])
	var a:=[];a.resize(13);a[0]=V;a[1]=N;a[4]=U;a[12]=FileAccess.get_file_as_bytes(D+"i").to_int32_array()
	a[10]=FileAccess.get_file_as_bytes(D+"b").to_int32_array();a[11]=FileAccess.get_file_as_bytes(D+"w").to_float32_array()
	var im:=ImporterMesh.new();im.add_surface(Mesh.PRIMITIVE_TRIANGLES,a);im.generate_lods(60.,25.,[])
	var me:=im.get_mesh();var mt:=StandardMaterial3D.new();mt.resource_name="BonecoFofinho";mt.albedo_texture=load("res://assets/characters/essency.jpg");mt.roughness=.7;me.surface_set_material(0,mt)
	var js:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(D+"json"));var raiz:=Node3D.new();raiz.name="Essency"
	var sk:=Skeleton3D.new();sk.name="Skeleton3D";raiz.add_child(sk);var sn:=Skin.new();var J:Dictionary=js["juntas"]
	for b in J:
		var p:=Vector3(J[b][0],J[b][1],J[b][2]);var k:=sk.add_bone("mixamorig_"+b);var pa:String=js["pais"][b]
		if pa!="":
			sk.set_bone_parent(k,sk.find_bone("mixamorig_"+pa));p-=Vector3(J[pa][0],J[pa][1],J[pa][2])
		sk.set_bone_rest(k,Transform3D(Basis(),p));sk.reset_bone_pose(k)
		sn.add_named_bind("mixamorig_"+b,Transform3D(Basis(),-Vector3(J[b][0],J[b][1],J[b][2])))
	var x:=MeshInstance3D.new();x.mesh=me;x.name="essency";sk.add_child(x);x.skin=sn;x.skeleton=NodePath("..")
	sk.owner=raiz;x.owner=raiz
	var ps:=PackedScene.new();ps.pack(raiz);print("salvo ",ResourceSaver.save(ps,a_[1],ResourceSaver.FLAG_COMPRESS)," ",me.get_aabb().size);raiz.free();quit()
