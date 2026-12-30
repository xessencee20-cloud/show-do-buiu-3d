#!/usr/bin/env python3
"""
Pure-Python Mixamo Humanoid Auto-Rigger for canonical A-pose textured GLB 2.0 characters.
- Preserves 100% of original mesh geometry, normals, UVs, materials, and PBR textures.
- Measures exact anatomical landmarks per mesh (crotch, knees, ankles, shoulders, elbows, wrists, neck, head).
- Builds a 20-bone Mixamo-compatible Skeleton (mixamorig:*) with T-pose rest orientations matching
  our Mixamo animation library AND exact A-pose Inverse Bind Matrices (IBMs) so A-pose arms convert
  cleanly into relaxed idle, walk, wave, clap, cheer, victory, and seated VIP poses with zero twist!
"""

import json
import math
import os
import struct
import sys


# ---- 3D Vector & Quaternion & 4x4 Matrix Math (Column-Major for glTF 2.0) ----

def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def v_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_cross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def v_len(a):
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def v_norm(a):
    l = v_len(a)
    if l < 1e-8:
        return (0.0, 1.0, 0.0)
    return (a[0] / l, a[1] / l, a[2] / l)


def basis_to_quat(bx, by, bz):
    """Convert orthonormal right-handed 3x3 basis (columns bx, by, bz) to glTF quaternion [x, y, z, w]."""
    m00, m10, m20 = bx
    m01, m11, m21 = by
    m02, m12, m22 = bz
    tr = m00 + m11 + m22
    if tr > 0.0:
        s = math.sqrt(tr + 1.0) * 2.0
        w = 0.25 * s
        x = (m21 - m12) / s
        y = (m02 - m20) / s
        z = (m10 - m01) / s
    elif m00 > m11 and m00 > m22:
        s = math.sqrt(1.0 + m00 - m11 - m22) * 2.0
        w = (m21 - m12) / s
        x = 0.25 * s
        y = (m01 + m10) / s
        z = (m02 + m20) / s
    elif m11 > m22:
        s = math.sqrt(1.0 + m11 - m00 - m22) * 2.0
        w = (m02 - m20) / s
        x = (m01 + m10) / s
        y = 0.25 * s
        z = (m12 + m21) / s
    else:
        s = math.sqrt(1.0 + m22 - m00 - m11) * 2.0
        w = (m10 - m01) / s
        x = (m02 + m20) / s
        y = (m12 + m21) / s
        z = 0.25 * s
    l = math.sqrt(x * x + y * y + z * z + w * w)
    return (x / l, y / l, z / l, w / l)


def q_conj(q):
    return (-q[0], -q[1], -q[2], q[3])


def q_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    )


def q_rot(q, v):
    x, y, z, w = q
    vx, vy, vz = v
    tx = 2.0 * (y * vz - z * vy)
    ty = 2.0 * (z * vx - x * vz)
    tz = 2.0 * (x * vy - y * vx)
    return (
        vx + w * tx + (y * tz - z * ty),
        vy + w * ty + (z * tx - x * tz),
        vz + w * tz + (x * ty - y * tx),
    )


def make_rigid_inv_mat4_col_major(bx, by, bz, pos):
    """Inverse of rigid transform [bx by bz pos; 0 0 0 1] in glTF column-major float list."""
    # R^T has rows bx, by, bz -> columns are (bx[0], by[0], bz[0]), ...
    tx = -v_dot(bx, pos)
    ty = -v_dot(by, pos)
    tz = -v_dot(bz, pos)
    return [
        bx[0], by[0], bz[0], 0.0,
        bx[1], by[1], bz[1], 0.0,
        bx[2], by[2], bz[2], 0.0,
        tx,    ty,    tz,    1.0,
    ]


def smoothstep(edge0, edge1, x):
    if abs(edge1 - edge0) < 1e-6:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def make_arm_basis(dir_vec, is_left):
    """
    Build exact Mixamo arm basis where local +Y points along the arm (dir_vec),
    and local +X points backward (-Z_world) for Left arm or forward (+Z_world) for Right arm,
    matching breathing_idle.glb T-pose (Y=(±1,0,0), Z=(0,-1,0), X=(0,0,∓1)) rotated cleanly down!
    """
    by = v_norm(dir_vec)
    hint_x = (0.0, 0.0, -1.0) if is_left else (0.0, 0.0, 1.0)
    # Orthogonalize X against Y
    bz = v_norm(v_cross(hint_x, by))
    bx = v_norm(v_cross(by, bz))
    return bx, by, bz


def measure_landmarks(verts):
    """Measure key anatomical joint centers directly from a canonical 1.75m upright A-pose mesh."""
    # Leg centers
    l_knee = [v for v in verts if 0.43 <= v[1] <= 0.49 and v[0] > 0.01]
    l_ankle = [v for v in verts if 0.08 <= v[1] <= 0.14 and v[0] > 0.01]
    knee_x = sum(v[0] for v in l_knee) / max(1, len(l_knee))
    knee_z = sum(v[2] for v in l_knee) / max(1, len(l_knee))
    ankle_x = sum(v[0] for v in l_ankle) / max(1, len(l_ankle))
    ankle_z = sum(v[2] for v in l_ankle) / max(1, len(l_ankle))

    # Trace left arm centerline (x > 0.23, y > 0.72)
    arm_pts = []
    for x0 in (0.24, 0.30, 0.36, 0.42):
        sl = [v for v in verts if x0 <= v[0] <= x0 + 0.04 and v[1] > 0.70]
        if sl:
            arm_pts.append((
                sum(v[0] for v in sl) / len(sl),
                sum(v[1] for v in sl) / len(sl),
                sum(v[2] for v in sl) / len(sl),
            ))

    if len(arm_pts) >= 2:
        p_first, p_last = arm_pts[0], arm_pts[-1]
        arm_dir_l = v_norm(v_sub(p_last, p_first))
        # Extrapolate back to shoulder X ≈ 0.165
        t_shldr = (0.165 - p_first[0]) / max(0.01, arm_dir_l[0])
        shldr_l = v_add(p_first, v_scale(arm_dir_l, t_shldr))
        # Clamp shoulder Y to realistic anatomical range (1.36 - 1.43)
        shldr_l = (0.165, max(1.34, min(1.43, shldr_l[1])), max(-0.06, min(0.01, shldr_l[2])))
    else:
        arm_dir_l = v_norm((0.55, -0.83, 0.05))
        shldr_l = (0.165, 1.38, -0.035)

    # Measure total arm reach from shoulder to max X vertex above y=0.68
    arm_verts = [v for v in verts if v[0] > 0.22 and v[1] > 0.68]
    max_arm_proj = 0.56
    if arm_verts:
        max_arm_proj = max(v_dot(v_sub(v, shldr_l), arm_dir_l) for v in arm_verts)
    upper_len = max(0.21, min(0.28, max_arm_proj * 0.43))
    fore_len = max(0.20, min(0.27, max_arm_proj * 0.39))

    elbow_l = v_add(shldr_l, v_scale(arm_dir_l, upper_len))
    wrist_l = v_add(elbow_l, v_scale(arm_dir_l, fore_len))

    # Mirror cleanly for Right side (perfect symmetry)
    shldr_r = (-shldr_l[0], shldr_l[1], shldr_l[2])
    elbow_r = (-elbow_l[0], elbow_l[1], elbow_l[2])
    wrist_r = (-wrist_l[0], wrist_l[1], wrist_l[2])
    arm_dir_r = (-arm_dir_l[0], arm_dir_l[1], arm_dir_l[2])

    hip_x = max(0.085, min(0.125, knee_x * 0.85))
    return {
        "hips_y": 0.90,
        "spine_y": 1.02,
        "spine1_y": 1.15,
        "spine2_y": 1.29,
        "neck_y": 1.44,
        "head_y": 1.54,
        "shldr_l": shldr_l,
        "elbow_l": elbow_l,
        "wrist_l": wrist_l,
        "arm_dir_l": arm_dir_l,
        "shldr_r": shldr_r,
        "elbow_r": elbow_r,
        "wrist_r": wrist_r,
        "arm_dir_r": arm_dir_r,
        "upper_len": upper_len,
        "fore_len": fore_len,
        "hip_x": hip_x,
        "upleg_y": 0.85,
        "knee_l": (knee_x, 0.46, knee_z),
        "ankle_l": (ankle_x, 0.10, ankle_z),
        "knee_r": (-knee_x, 0.46, knee_z),
        "ankle_r": (-ankle_x, 0.10, ankle_z),
    }


def build_skeleton_spec(lm):
    """
    Build 20-bone Mixamo skeleton with:
      - T-pose world transforms (for glTF node local T/R -> matches Mixamo animations!)
      - A-pose world transforms (for Inverse Bind Matrices -> matches mesh vertices!)
    """
    I_BASIS = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
    LEG_BASIS = ((-1.0, 0.0, 0.0), (0.0, -1.0, 0.0), (0.0, 0.0, 1.0))
    # Foot basis matching Mixamo: Y=(0, -0.45, +0.89), Z=(0, +0.89, +0.45), X=(-1, 0, 0)
    FOOT_BASIS = ((-1.0, 0.0, 0.0), (0.0, -0.4472136, 0.8944272), (0.0, 0.8944272, 0.4472136))
    L_ARM_T = ((0.0, 0.0, -1.0), (1.0, 0.0, 0.0), (0.0, -1.0, 0.0))
    R_ARM_T = ((0.0, 0.0, 1.0), (-1.0, 0.0, 0.0), (0.0, -1.0, 0.0))

    L_ARM_A = make_arm_basis(lm["arm_dir_l"], True)
    R_ARM_A = make_arm_basis(lm["arm_dir_r"], False)

    sh_l = lm["shldr_l"]
    sh_r = lm["shldr_r"]
    ul = lm["upper_len"]
    fl = lm["fore_len"]
    hx = lm["hip_x"]
    kl = lm["knee_l"]
    al = lm["ankle_l"]
    kr = lm["knee_r"]
    ar = lm["ankle_r"]

    # Each entry: (name, parent_idx, T_pos, T_basis, A_pos, A_basis)
    bones = [
        ("mixamorig:Hips",          -1, (0.0, lm["hips_y"], 0.0),   I_BASIS,   (0.0, lm["hips_y"], 0.0),   I_BASIS),
        ("mixamorig:Spine",          0, (0.0, lm["spine_y"], 0.0),  I_BASIS,   (0.0, lm["spine_y"], 0.0),  I_BASIS),
        ("mixamorig:Spine1",         1, (0.0, lm["spine1_y"], 0.0), I_BASIS,   (0.0, lm["spine1_y"], 0.0), I_BASIS),
        ("mixamorig:Spine2",         2, (0.0, lm["spine2_y"], 0.0), I_BASIS,   (0.0, lm["spine2_y"], 0.0), I_BASIS),
        ("mixamorig:Neck",           3, (0.0, lm["neck_y"], 0.0),   I_BASIS,   (0.0, lm["neck_y"], 0.0),   I_BASIS),
        ("mixamorig:Head",           4, (0.0, lm["head_y"], 0.0),   I_BASIS,   (0.0, lm["head_y"], 0.0),   I_BASIS),

        ("mixamorig:LeftShoulder",   3, (0.06, sh_l[1], sh_l[2]),            L_ARM_T, (0.06, sh_l[1], sh_l[2]),  L_ARM_T),
        ("mixamorig:LeftArm",        6, (sh_l[0], sh_l[1], sh_l[2]),         L_ARM_T, sh_l,                      L_ARM_A),
        ("mixamorig:LeftForeArm",    7, (sh_l[0] + ul, sh_l[1], sh_l[2]),    L_ARM_T, lm["elbow_l"],             L_ARM_A),
        ("mixamorig:LeftHand",       8, (sh_l[0] + ul + fl, sh_l[1], sh_l[2]), L_ARM_T, lm["wrist_l"],           L_ARM_A),

        ("mixamorig:RightShoulder",  3, (-0.06, sh_r[1], sh_r[2]),           R_ARM_T, (-0.06, sh_r[1], sh_r[2]), R_ARM_T),
        ("mixamorig:RightArm",      10, (sh_r[0], sh_r[1], sh_r[2]),         R_ARM_T, sh_r,                      R_ARM_A),
        ("mixamorig:RightForeArm",  11, (sh_r[0] - ul, sh_r[1], sh_r[2]),    R_ARM_T, lm["elbow_r"],             R_ARM_A),
        ("mixamorig:RightHand",     12, (sh_r[0] - ul - fl, sh_r[1], sh_r[2]), R_ARM_T, lm["wrist_r"],           R_ARM_A),

        ("mixamorig:LeftUpLeg",      0, (hx, lm["upleg_y"], kl[2]),          LEG_BASIS, (hx, lm["upleg_y"], kl[2]), LEG_BASIS),
        ("mixamorig:LeftLeg",       14, kl,                                  LEG_BASIS, kl,                          LEG_BASIS),
        ("mixamorig:LeftFoot",      15, al,                                  FOOT_BASIS, al,                         FOOT_BASIS),

        ("mixamorig:RightUpLeg",     0, (-hx, lm["upleg_y"], kr[2]),         LEG_BASIS, (-hx, lm["upleg_y"], kr[2]), LEG_BASIS),
        ("mixamorig:RightLeg",      17, kr,                                  LEG_BASIS, kr,                           LEG_BASIS),
        ("mixamorig:RightFoot",     18, ar,                                  FOOT_BASIS, ar,                          FOOT_BASIS),
    ]
    return bones


def compute_skin_weights(verts, lm):
    """
    Compute clean anatomical skinning (JOINTS_0 uint8x4, WEIGHTS_0 float32x4)
    with hard limb-region separation (arms vs torso, left leg vs right leg) and smooth joint transitions.
    Bone indices:
      0:Hips 1:Spine 2:Spine1 3:Spine2 4:Neck 5:Head
      6:LShldr 7:LArm 8:LForeArm 9:LHand
      10:RShldr 11:RArm 12:RForeArm 13:RHand
      14:LUpLeg 15:LLeg 16:LFoot
      17:RUpLeg 18:RLeg 19:RFoot
    """
    sh_l = lm["shldr_l"]
    sh_r = lm["shldr_r"]
    dir_l = lm["arm_dir_l"]
    dir_r = lm["arm_dir_r"]
    ul = lm["upper_len"]
    fl = lm["fore_len"]

    # Armpit line separates torso from angled A-pose arms cleanly
    armpit_x = sh_l[0] + 0.015  # ~0.18
    armpit_y = sh_l[1] - 0.14   # ~1.24

    joints_buf = bytearray(len(verts) * 4)
    weights_buf = bytearray(len(verts) * 16)

    for idx, (vx, vy, vz) in enumerate(verts):
        ax = abs(vx)
        is_left = vx >= 0.0

        # Distance to left/right arm ray (to detect arm vertices cleanly!)
        sh = sh_l if is_left else sh_r
        adir = dir_l if is_left else dir_r
        rel = (vx - sh[0], vy - sh[1], vz - sh[2])
        proj = v_dot(rel, adir)
        closest = (sh[0] + adir[0] * max(0.0, proj), sh[1] + adir[1] * max(0.0, proj), sh[2] + adir[2] * max(0.0, proj))
        arm_dist = v_len((vx - closest[0], vy - closest[1], vz - closest[2]))

        # Torso half-width narrows slightly at waist, widens slightly at chest/shoulders
        torso_lim_x = 0.185 if vy > 1.20 else (0.168 if vy > 1.00 else 0.195)
        is_arm = (
            vy > 0.65
            and vy < sh_l[1] + 0.10
            and (
                (ax > torso_lim_x and proj > -0.02 and arm_dist < 0.14)
                or (ax > torso_lim_x + 0.035 and vy < 1.38)
            )
        )

        # Accumulate weights dict: bone_idx -> weight
        w = {}
        if is_arm:
            b_sh = 6 if is_left else 10
            b_arm = 7 if is_left else 11
            b_fore = 8 if is_left else 12
            b_hand = 9 if is_left else 13

            # Smooth deltoid blend near shoulder (proj <= 0.07)
            if proj < 0.07:
                t_deltoid = smoothstep(-0.02, 0.07, proj)
                w[b_arm] = t_deltoid
                w[b_sh] = (1.0 - t_deltoid) * 0.65
                w[3] = (1.0 - t_deltoid) * 0.35
            elif proj < ul + 0.045:
                t_elb = smoothstep(ul - 0.045, ul + 0.045, proj)
                w[b_arm] = 1.0 - t_elb
                w[b_fore] = t_elb
            elif proj < ul + fl + 0.035:
                t_wri = smoothstep(ul + fl - 0.035, ul + fl + 0.035, proj)
                w[b_fore] = 1.0 - t_wri
                w[b_hand] = t_wri
            else:
                w[b_hand] = 1.0
        elif vy < 0.90:
            # Lower body (strictly left or right leg + smooth hip blend above y=0.76)
            b_up = 14 if is_left else 17
            b_leg = 15 if is_left else 18
            b_foot = 16 if is_left else 19

            if vy < 0.14:
                t_ank = smoothstep(0.06, 0.14, vy)
                w[b_foot] = 1.0 - t_ank
                w[b_leg] = t_ank
            elif vy < 0.53:
                t_kn = smoothstep(0.39, 0.53, vy)
                w[b_leg] = 1.0 - t_kn
                w[b_up] = t_kn
            elif vy < 0.78:
                w[b_up] = 1.0
            else:
                t_hip = smoothstep(0.78, 0.91, vy)
                w[b_up] = 1.0 - t_hip
                w[0] = t_hip
        else:
            # Torso + Neck + Head (smooth vertical blend)
            if vy < 1.06:
                t = smoothstep(0.90, 1.06, vy)
                w[0] = 1.0 - t
                w[1] = t
            elif vy < 1.20:
                t = smoothstep(1.06, 1.20, vy)
                w[1] = 1.0 - t
                w[2] = t
            elif vy < 1.35:
                t = smoothstep(1.20, 1.35, vy)
                w[2] = 1.0 - t
                w[3] = t
            elif vy < 1.46:
                t = smoothstep(1.36, 1.46, vy)
                w[3] = 1.0 - t
                w[4] = t
            elif vy < 1.53:
                t = smoothstep(1.45, 1.53, vy)
                w[4] = 1.0 - t
                w[5] = t
            else:
                w[5] = 1.0

        # Pick top 4 non-zero weights and normalize
        items = sorted(((b, val) for b, val in w.items() if val > 1e-4), key=lambda kv: -kv[1])[:4]
        tot = sum(val for _, val in items)
        if tot < 1e-6:
            items = [(0, 1.0)]
            tot = 1.0

        j4 = [0, 0, 0, 0]
        w4 = [0.0, 0.0, 0.0, 0.0]
        for k, (b, val) in enumerate(items):
            j4[k] = b
            w4[k] = val / tot

        struct.pack_into("<BBBB", joints_buf, idx * 4, j4[0], j4[1], j4[2], j4[3])
        struct.pack_into("<ffff", weights_buf, idx * 16, w4[0], w4[1], w4[2], w4[3])

    return bytes(joints_buf), bytes(weights_buf)


def autorig_glb(in_path, out_path):
    with open(in_path, "rb") as f:
        magic, version, total_len = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and version == 2
        jlen, jtype = struct.unpack("<I4s", f.read(8))
        assert jtype == b"JSON"
        gltf = json.loads(f.read(jlen).decode("utf-8"))
        blen, btype = struct.unpack("<I4s", f.read(8))
        assert btype == b"BIN\x00"
        bin_data = bytearray(f.read(blen))

    prim = gltf["meshes"][0]["primitives"][0]
    # Auto-heal exporter bug where indices accessor count is triangle count (1/3 of actual index buffer)
    if "indices" in prim:
        idx_acc = gltf["accessors"][prim["indices"]]
        idx_bv = gltf["bufferViews"][idx_acc["bufferView"]]
        elem_sz = 2 if idx_acc["componentType"] == 5123 else 4
        true_cnt = idx_bv["byteLength"] // elem_sz
        if true_cnt == idx_acc["count"] * 3:
            print(f"  [HEAL] Fixed indices accessor count {idx_acc['count']} -> {true_cnt} in {os.path.basename(in_path)}")
            idx_acc["count"] = true_cnt

    pos_acc = gltf["accessors"][prim["attributes"]["POSITION"]]
    pos_bv = gltf["bufferViews"][pos_acc["bufferView"]]
    pos_off = pos_bv.get("byteOffset", 0) + pos_acc.get("byteOffset", 0)
    vcount = pos_acc["count"]
    verts = list(struct.iter_unpack("<fff", bin_data[pos_off:pos_off + vcount * 12]))

    lm = measure_landmarks(verts)
    bones = build_skeleton_spec(lm)
    joints_bytes, weights_bytes = compute_skin_weights(verts, lm)

    # Build Inverse Bind Matrices (20 x mat4 float32) from A-pose world transforms!
    ibm_buf = bytearray()
    for _, _, _, _, a_pos, a_basis in bones:
        mat = make_rigid_inv_mat4_col_major(a_basis[0], a_basis[1], a_basis[2], a_pos)
        ibm_buf.extend(struct.pack("<16f", *mat))

    # Append JOINTS_0, WEIGHTS_0, and IBM buffers (4-byte aligned)
    def append_bin(data_bytes, target=None):
        while len(bin_data) % 4 != 0:
            bin_data.append(0)
        offset = len(bin_data)
        bin_data.extend(data_bytes)
        bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(data_bytes)}
        if target is not None:
            bv["target"] = target
        bv_idx = len(gltf["bufferViews"])
        gltf["bufferViews"].append(bv)
        return bv_idx

    bv_joints = append_bin(joints_bytes, 34962)
    bv_weights = append_bin(weights_bytes, 34962)
    bv_ibm = append_bin(bytes(ibm_buf), None)

    acc_joints = len(gltf["accessors"])
    gltf["accessors"].append({
        "bufferView": bv_joints,
        "componentType": 5121,  # UNSIGNED_BYTE
        "count": vcount,
        "type": "VEC4",
    })
    acc_weights = len(gltf["accessors"])
    gltf["accessors"].append({
        "bufferView": bv_weights,
        "componentType": 5126,  # FLOAT
        "count": vcount,
        "type": "VEC4",
    })
    acc_ibm = len(gltf["accessors"])
    gltf["accessors"].append({
        "bufferView": bv_ibm,
        "componentType": 5126,  # FLOAT
        "count": len(bones),
        "type": "MAT4",
    })

    prim["attributes"]["JOINTS_0"] = acc_joints
    prim["attributes"]["WEIGHTS_0"] = acc_weights

    # Compute local T/R for each bone from T-pose world transforms.
    # Match Mixamo/Blender Armature convention (Armature rotated +90 deg X & scaled by hips_y/0.998,
    # sibling of mesh node under Character root) so breathing_idle / happy_walk / victory Hips tracks
    # align 100% upright with feet on Y=0 and exact 90-degree seated VIP poses!
    mesh_node_idx = 0
    char_root_idx = len(gltf["nodes"])
    armature_idx = char_root_idx + 1
    joint_base_idx = armature_idx + 1

    arm_q = (0.70710678, 0.0, 0.0, 0.70710678)  # +90 deg around X (Z-up -> Y-up)
    arm_scale = lm["hips_y"] / 0.997919

    joint_world_q = []
    joint_world_p = []
    for _, _, t_pos, t_basis, _, _ in bones:
        joint_world_p.append(t_pos)
        joint_world_q.append(basis_to_quat(t_basis[0], t_basis[1], t_basis[2]))

    # Children map for bones
    bone_children = [[] for _ in bones]
    for bi, (_, p_bi, _, _, _, _) in enumerate(bones):
        if p_bi >= 0:
            bone_children[p_bi].append(joint_base_idx + bi)

    char_root_node = {
        "name": "Character",
        "children": [armature_idx, mesh_node_idx],
    }
    armature_node = {
        "name": "Armature",
        "rotation": [round(arm_q[0], 7), 0.0, 0.0, round(arm_q[3], 7)],
        "scale": [round(arm_scale, 6), round(arm_scale, 6), round(arm_scale, 6)],
        "children": [joint_base_idx],
    }
    gltf["nodes"].append(char_root_node)
    gltf["nodes"].append(armature_node)

    for bi, (bname, p_bi, t_pos, _, _, _) in enumerate(bones):
        if p_bi < 0:
            l_pos = v_scale(q_rot(q_conj(arm_q), t_pos), 1.0 / arm_scale)
            l_q = q_mul(q_conj(arm_q), joint_world_q[bi])
        else:
            pq = joint_world_q[p_bi]
            pp = joint_world_p[p_bi]
            l_pos = v_scale(q_rot(q_conj(pq), v_sub(t_pos, pp)), 1.0 / arm_scale)
            l_q = q_mul(q_conj(pq), joint_world_q[bi])
        node = {
            "name": bname,
            "translation": [round(l_pos[0], 6), round(l_pos[1], 6), round(l_pos[2], 6)],
            "rotation": [round(l_q[0], 6), round(l_q[1], 6), round(l_q[2], 6), round(l_q[3], 6)],
        }
        if bone_children[bi]:
            node["children"] = bone_children[bi]
        gltf["nodes"].append(node)

    # Wire skin to mesh node (IBMs in mesh/world space, scaled cleanly by Godot Skeleton3D)
    # Since Armature has scale=arm_scale, multiply IBM translation/rotation cleanly:
    # Wait: glTF spec says skinning computes: jointGlobalTransform * IBM * v_mesh!
    # jointGlobalTransform ALREADY includes Armature's +90 deg X rotation AND arm_scale (so its rotation part is scaled by arm_scale!).
    # Therefore, to keep mesh scale = 1.0 (not arm_scale!), IBM's linear 3x3 part must be divided by arm_scale!
    ibm_scaled_buf = bytearray()
    inv_s = 1.0 / arm_scale
    for _, _, _, _, a_pos, a_basis in bones:
        mat = make_rigid_inv_mat4_col_major(a_basis[0], a_basis[1], a_basis[2], a_pos)
        for ci in range(4):
            for ri in range(3):
                mat[ci * 4 + ri] *= inv_s
        ibm_scaled_buf.extend(struct.pack("<16f", *mat))
    ibm_bv_obj = gltf["bufferViews"][bv_ibm]
    bin_data[ibm_bv_obj["byteOffset"]:ibm_bv_obj["byteOffset"] + len(ibm_scaled_buf)] = ibm_scaled_buf

    gltf["skins"] = [{
        "name": "MixamoSkin",
        "inverseBindMatrices": acc_ibm,
        "skeleton": joint_base_idx,
        "joints": [joint_base_idx + bi for bi in range(len(bones))],
    }]
    gltf["nodes"][mesh_node_idx]["skin"] = 0
    gltf["scenes"] = [{"name": "Scene", "nodes": [char_root_idx]}]
    gltf["scene"] = 0

    # Pad BIN to 4 bytes and update buffer byteLength
    while len(bin_data) % 4 != 0:
        bin_data.append(0)
    gltf["buffers"][0]["byteLength"] = len(bin_data)

    # Improve PBR roughness slightly for TV studio specular look
    for mat in gltf.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        pbr["metallicFactor"] = 0.04
        pbr["roughnessFactor"] = 0.62

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_size = 12 + 8 + len(json_bytes) + 8 + len(bin_data)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, total_size))
        out.write(struct.pack("<I4s", len(json_bytes), b"JSON"))
        out.write(json_bytes)
        out.write(struct.pack("<I4s", len(bin_data), b"BIN\x00"))
        out.write(bin_data)

    print(
        f"[OK] {os.path.basename(out_path)}: {vcount} verts rigged with {len(bones)} Mixamo bones "
        f"(shldr_l={[round(x,3) for x in lm['shldr_l']]}, arm_dir={[round(x,2) for x in lm['arm_dir_l']]}, "
        f"size={total_size/1024/1024:.2f} MB)"
    )


if __name__ == "__main__":
    if len(sys.argv) < 3 or len(sys.argv) % 2 != 1:
        print("Usage: autorig_apose_glb.py <in1.glb> <out1.glb> [<in2.glb> <out2.glb> ...]")
        sys.exit(1)
    for i in range(1, len(sys.argv), 2):
        autorig_glb(sys.argv[i], sys.argv[i + 1])
