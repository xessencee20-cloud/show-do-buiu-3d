extends SceneTree
# monta .scn com esqueleto compatível com as animações do jogo
const OUT="/tmp/proj2/assets/characters/"
const BN=["Hips","Spine","Spine1","Spine2","Neck","Head","LeftShoulder","LeftArm","LeftForeArm","LeftHand","RightShoulder","RightArm","RightForeArm","RightHand","LeftUpLeg","LeftLeg","LeftFoot","RightUpLeg","RightLeg","RightFoot"]
const NX={"Hips":"Spine","Spine":"Spine1","Spine1":"Spine2","Spine2":"Neck","Neck":"Head","LeftArm":"LeftForeArm","LeftForeArm":"LeftHand","LeftHand":"LeftTip","RightArm":"RightForeArm","RightForeArm":"RightHand","RightHand":"RightTip","LeftUpLeg":"LeftLeg","LeftLeg":"LeftFoot","RightUpLeg":"RightLeg","RightLeg":"RightFoot"}
func _initialize():call_deferred("go")
func rd(n,k):return FileAccess.get_file_as_bytes("/tmp/f5/out/%s.%s"%[n,k])
func go():
	DirAccess.make_dir_recursive_absolute(OUT)
	var old=load("res://assets/characters_ref/buiu.scn").instantiate();root.add_child(old);await process_frame
	var os:Skeleton3D=old.find_children("*","Skeleton3D",true,false)[0]
	for n in OS.get_cmdline_user_args():
		var src=n if n!="essency" else "essencyc"
		var v=rd(src,"v").to_float32_array();var nn=rd(src,"n").to_float32_array();var u=rd(src,"u").to_float32_array();var a=[];a.resize(13);var c=v.size()/3
		var V=PackedVector3Array();var N=PackedVector3Array();var U=PackedVector2Array();V.resize(c);N.resize(c);U.resize(c)
		for i in c:V[i]=Vector3(v[i*3],v[i*3+1],v[i*3+2]);N[i]=Vector3(nn[i*3],nn[i*3+1],nn[i*3+2]);U[i]=Vector2(u[i*2],u[i*2+1])
		a[0]=V;a[1]=N;a[4]=U;a[12]=rd(src,"i").to_int32_array()
		if n!="essency":a[10]=rd(n,"b").to_int32_array();a[11]=rd(n,"w").to_float32_array()
		var im=ImporterMesh.new();im.add_surface(3,a);im.generate_lods(60.,25.,[])
		var me=im.get_mesh();var mt=StandardMaterial3D.new();mt.resource_name="BonecoFofinho";mt.albedo_texture=load("res://assets/characters/%s.jpg"%n);mt.roughness=.7;me.surface_set_material(0,mt)
		var x=MeshInstance3D.new();x.mesh=me;x.name=n
		var rootn:Node3D
		if n=="essency":
			rootn=Node3D.new();rootn.add_child(x)
		else:
			rootn=Node3D.new();var ar=Node3D.new();ar.name="Armature";ar.basis=Basis(Vector3(1,0,0),Vector3(0,0,1),Vector3(0,-1,0));rootn.add_child(ar)
			var sk=Skeleton3D.new();sk.name="Skeleton3D";ar.add_child(sk);sk.add_child(x)
			var js=JSON.parse_string(FileAccess.get_file_as_string("/tmp/f5/out/%s.json"%n));var inv=ar.basis.inverse();var G={};var sn=Skin.new()
			for b in BN:
				var oi=os.find_bone("mixamorig_"+b);var bs:Basis=os.get_bone_global_rest(oi).basis.orthonormalized()
				if NX.has(b) and ("Arm" in b or "Hand" in b or "Leg" in b):
					var p=js[b];var q=js[NX[b]];var d=(inv*(Vector3(q[0],q[1],q[2])-Vector3(p[0],p[1],p[2]))).normalized()
					bs=Basis(Quaternion(bs.y.normalized(),d))*bs
				var o=js[b];var g=Transform3D(bs,inv*Vector3(o[0],o[1],o[2]));G[b]=g
				var k=sk.add_bone("mixamorig_"+b);var pi=os.get_bone_parent(oi)
				if pi>=0:
					var pn=str(os.get_bone_name(pi)).trim_prefix("mixamorig_");sk.set_bone_parent(k,sk.find_bone("mixamorig_"+pn));sk.set_bone_rest(k,G[pn].affine_inverse()*g)
				else:sk.set_bone_rest(k,g)
				sn.add_named_bind("mixamorig_"+b,(Transform3D(ar.basis,Vector3.ZERO)*g).affine_inverse())
			for k in sk.get_bone_count():sk.reset_bone_pose(k)
			x.skin=sn;x.skeleton=NodePath("..")
		rootn.name=n.capitalize()
		for q in rootn.find_children("*","",true,false):q.owner=rootn
		var ps=PackedScene.new();ps.pack(rootn);print(n," ",ResourceSaver.save(ps,OUT+n+".scn",ResourceSaver.FLAG_COMPRESS)," alt ",me.get_aabb().size)
	quit()
