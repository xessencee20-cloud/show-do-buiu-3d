extends SceneTree
const POSES={"idle":[70,14,0],"cheer":[-52,-30,-8],"clap":[46,-92,0]}
func _initialize(): call_deferred("go")
func rf(n,e):return FileAccess.get_file_as_bytes("/tmp/r2/crowd/%s.%s"%[n,e])
func go():
	for n in ["buiu","windust","juju","nynxy","remix","fainho"]:
		var m=load("res://assets/characters/%s.scn"%n).instantiate();root.add_child(m)
		var x=m.find_children("*","MeshInstance3D",true,false)[0];var sk=m.find_children("*","Skeleton3D",true,false)[0]
		var fv=rf(n,"v").to_float32_array();var fn=rf(n,"n").to_float32_array();var fc=rf(n,"c").to_float32_array()
		var V=PackedVector3Array();var N=PackedVector3Array();var C=PackedColorArray()
		for i in fv.size()/3:
			V.append(Vector3(fv[i*3],fv[i*3+1],fv[i*3+2]));N.append(Vector3(fn[i*3],fn[i*3+1],fn[i*3+2]));C.append(Color(fc[i*3],fc[i*3+1],fc[i*3+2]))
		var a=[];a.resize(Mesh.ARRAY_MAX);a[0]=V;a[1]=N;a[3]=C;a[10]=rf(n,"b").to_int32_array();a[11]=rf(n,"w").to_float32_array();a[12]=rf(n,"i").to_int32_array()
		pass
		for k in POSES:
			var q=POSES[k]
			sk.reset_bone_poses()
			for d in [["LeftArm",q[0]],["RightArm",-q[0]],["LeftForeArm",q[1]],["RightForeArm",-q[1]],["Head",q[2]]]:
				var b=sk.find_bone("mixamorig_"+d[0]);var pa=sk.get_bone_parent(b)
				var ax=Vector3(1,0,0) if d[0]=="Head" else Vector3(0,-1,0)
				if k=="clap" and d[0].ends_with("ForeArm"):ax=Vector3(0,0,1)*(1 if true else 1)
				var tg=Basis(ax,deg_to_rad(d[1]))*sk.get_bone_global_rest(b).basis
				sk.set_bone_pose_rotation(b,(sk.get_bone_global_rest(pa).basis.inverse()*tg).get_rotation_quaternion())
			await process_frame
			var sn=x.skin;var M=[]
			for q2 in sn.get_bind_count():
				var bi=sn.get_bind_bone(q2)
				if bi<0:bi=sk.find_bone(sn.get_bind_name(q2))
				M.append(sk.get_bone_global_pose(bi)*sn.get_bind_pose(q2))
			var xf=sk.global_transform
			var out=[];out.resize(Mesh.ARRAY_MAX);var v2=PackedVector3Array();var n2=PackedVector3Array();var B=a[10];var W=a[11]
			for i in V.size():
				var p=Vector3.ZERO;var nn=Vector3.ZERO
				for h in 4:
					p+=W[i*4+h]*(M[B[i*4+h]]*V[i]);nn+=W[i*4+h]*(M[B[i*4+h]].basis*N[i])
				v2.append(xf*p-Vector3(0,.78,0));n2.append((xf.basis*nn).normalized())
			out[0]=v2;out[1]=n2;out[3]=C;out[12]=a[12]
			var fm=ArrayMesh.new();fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
			print(n," ",k," ",fm.get_aabb()," ",ResourceSaver.save(fm,"res://assets/crowd/%s_%s.res"%[n,k],ResourceSaver.FLAG_COMPRESS))
		m.free()
	quit()
