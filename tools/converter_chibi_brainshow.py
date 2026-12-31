#!/usr/bin/env python3
"""
SHOW DO BUIU 3D — Conversor 3D Estilo Brain Show (Chibi Vinyl-Toy + Auto-Rig Mixamo Chibi + Pintura 360°).

Transforma os 7 modelos 3D oficiais (assets/models/contestants/*-custom.glb) e as 7 ilustrações
estilo Brain Show (personagens_7_liso/*.jpg) em 7 bonecos 3D estilizados chibi prontos para Godot 4:
  1. Deformação volumétrica C2 (PCHIP) para proporções Brain Show (cabeça grande ~37%, torso compacto,
     pernas curtas e tênis robustos; Essency com cabeça chibi + cadeira motorizada preservada em Y=0).
  2. Recálculo de normais suaves soldadas por posição (acabamento liso estilo vinil/Pixar, zero facetas).
  3. Atlas 1024x1024 de alta nitidez:
     - Faixa superior (448 px): Panorama 360° cilíndrico contínuo da cabeça chibi (rosto frontal 1:1
       com olhos/óculos/sorriso nítidos, transição smoothstep nas têmporas/bochechas, nuca 100% cabelo).
     - Faixa inferior (564 px): Corpo limpo sem halo cinza (flood-fill adaptativo + proteção do torso
       branco do Remix + erosão 4px + dilatação pura).
  4. Auto-Rig Mixamo de 20 ossos recalibrado dinamicamente para proporções chibi (nos 6 em pé), mantendo
     compatibilidade total com as 10 animações Mixamo e pose sentada nas bancadas VIP!
"""

from __future__ import annotations

import io
import json
import math
import os
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import binary_dilation, binary_erosion, distance_transform_edt, label

REPO_ROOT = Path(__file__).resolve().parent.parent
CONTESTANTS_DIR = REPO_ROOT / "assets" / "models" / "contestants"
PORTRAITS_DIR = REPO_ROOT / "assets" / "portraits"
PACK_IMG_DIR = Path("/tmp/brainshow_pack/personagens_7_liso")

# Importa matemática de esqueleto/quaternions do autorig existente
sys.path.insert(0, str(REPO_ROOT / "tools"))
import autorig_apose_glb as ar


CHARACTERS = {
    "buiu": {
        "img": "6_Buiu.jpg",
        "target_h": 1.52,
        "neck_frac_img": 0.635,
        "hair_color": (46, 36, 30),
        "skin_color": (214, 168, 138),
        "hair_line_frac": 0.45,
        "hair_long": False,
        "motorized": False,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
    "windust": {
        "img": "2_Windsut.jpg",
        "target_h": 1.52,
        "neck_frac_img": 0.630,
        "hair_color": (44, 34, 28),
        "skin_color": (214, 170, 142),
        "hair_line_frac": 0.45,
        "hair_long": False,
        "smooth_face_extra": True,
        "motorized": False,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
    "juju": {
        "img": "3_Juju.jpg",
        "target_h": 1.50,
        "neck_frac_img": 0.635,
        "hair_color": (52, 42, 36),
        "skin_color": (228, 186, 162),
        "hair_line_frac": 0.96,
        "hair_long": True,
        "motorized": False,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
    "nynxy": {
        "img": "4_Nynxy.jpg",
        "target_h": 1.50,
        "neck_frac_img": 0.635,
        "hair_color": (166, 74, 34),
        "skin_color": (232, 188, 166),
        "hair_line_frac": 0.96,
        "hair_long": True,
        "motorized": False,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
    "remix": {
        "img": "1_Remix.jpg",
        "target_h": 1.52,
        "neck_frac_img": 0.640,
        "hair_color": (46, 36, 30),
        "skin_color": (208, 158, 126),
        "hair_line_frac": 0.44,
        "hair_long": False,
        "protect_white_torso": True,
        "motorized": False,
        "bg_diff": 22.0,
        "bg_sat": 18.0,
    },
    "fainho": {
        "img": "5_Fainho.jpg",
        "target_h": 1.54,
        "neck_frac_img": 0.645,
        "hair_color": (52, 40, 32),
        "skin_color": (222, 178, 154),
        "hair_line_frac": 0.56,
        "hair_long": False,
        "has_headset": True,
        "motorized": False,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
    "essency": {
        "img": "7_Essency.jpg",
        "target_h": 1.35,
        "neck_frac_img": 0.680,
        "hair_color": (64, 48, 38),
        "skin_color": (224, 180, 156),
        "hair_line_frac": 0.48,
        "hair_long": False,
        "motorized": True,
        "bg_diff": 24.0,
        "bg_sat": 20.0,
    },
}


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, version, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and version == 2, f"GLB inválido: {path}"
    jlen, jtype = struct.unpack_from("<II", data, 12)
    assert jtype == 0x4E4F534A
    gltf = json.loads(data[20 : 20 + jlen].decode("utf-8"))
    pos = 20 + jlen
    blen, btype = struct.unpack_from("<II", data, pos)
    assert btype == 0x004E4942
    bin_chunk = data[pos + 8 : pos + 8 + blen]
    return gltf, bin_chunk


def read_accessor_np(gltf: dict, bin_chunk: bytes, acc_idx: int) -> np.ndarray:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    ct = acc["componentType"]
    dt = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[ct]
    nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
    count = acc["count"]
    stride = bv.get("byteStride", 0)
    item_bytes = np.dtype(dt).itemsize * nc
    if stride and stride != item_bytes:
        out = np.empty((count, nc), dtype=dt)
        for i in range(count):
            s = off + i * stride
            out[i] = np.frombuffer(bin_chunk[s : s + item_bytes], dtype=dt)
        return out.reshape(count) if nc == 1 else out
    arr = np.frombuffer(bin_chunk[off : off + count * item_bytes], dtype=dt)
    return arr.copy() if nc == 1 else arr.reshape(count, nc).copy()


def weld_mesh(verts: np.ndarray, indices: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Solda vértices coincidentes (quantizados em 0.25mm) para normais perfeitamente suaves e zero costuras."""
    q = np.round(verts * 4000.0).astype(np.int64)
    _, unique_idx, inv = np.unique(q, axis=0, return_index=True, return_inverse=True)
    new_verts = verts[unique_idx].astype(np.float32)
    new_indices = inv[indices].astype(np.uint32)
    tris = new_indices.reshape(-1, 3)
    valid = (tris[:, 0] != tris[:, 1]) & (tris[:, 1] != tris[:, 2]) & (tris[:, 0] != tris[:, 2])
    return new_verts, tris[valid].reshape(-1)


def extract_clean_foreground(img_rgb: np.ndarray, cfg: dict) -> tuple[np.ndarray, tuple[int, int, int, int]]:
    """Flood-fill adaptativo pelas bordas + proteção da camiseta branca do Remix."""
    h, w, _ = img_rgb.shape
    arr = img_rgb.astype(np.float32)

    border = np.zeros((h, w), dtype=bool)
    border[:18, :] = True
    border[-18:, :] = True
    border[:, :18] = True
    border[:, -18:] = True
    by, bx = np.where(border)
    yn = by / float(h)
    xn = bx / float(w)
    design = np.stack([np.ones_like(xn), xn, yn, xn * xn, xn * yn, yn * yn], axis=1)
    coeffs, _, _, _ = np.linalg.lstsq(design, arr[by, bx], rcond=None)

    gy, gx = np.mgrid[0:h, 0:w]
    gyn = gy.astype(np.float32) / float(h)
    gxn = gx.astype(np.float32) / float(w)
    bg_fit = (
        coeffs[0]
        + coeffs[1] * gxn[..., None]
        + coeffs[2] * gyn[..., None]
        + coeffs[3] * (gxn * gxn)[..., None]
        + coeffs[4] * (gxn * gyn)[..., None]
        + coeffs[5] * (gyn * gyn)[..., None]
    )

    diff = np.linalg.norm(arr - bg_fit, axis=2)
    sat = arr.max(axis=2) - arr.min(axis=2)
    gx_img = np.linalg.norm(arr[:, 1:] - arr[:, :-1], axis=2)
    gy_img = np.linalg.norm(arr[1:, :] - arr[:-1, :], axis=2)
    grad = np.zeros((h, w), dtype=np.float32)
    grad[:, :-1] = np.maximum(grad[:, :-1], gx_img)
    grad[:-1, :] = np.maximum(grad[:-1, :], gy_img)

    bg_diff = float(cfg.get("bg_diff", 24.0))
    bg_sat = float(cfg.get("bg_sat", 20.0))
    bg_grad = float(cfg.get("bg_grad", 14.0))

    cand_bg = (diff < bg_diff) & (sat < bg_sat) & (grad < bg_grad)

    # Protege a camiseta branca central do Remix (em proporção chibi: gyn 0.36..0.68, gxn 0.24..0.76)
    if cfg.get("protect_white_torso", False):
        torso_box = (gyn >= 0.36) & (gyn <= 0.68) & (gxn >= 0.24) & (gxn <= 0.76)
        cand_bg = np.where(torso_box, (diff < 6.0) & (sat < 5.0) & (grad < 4.0), cand_bg)

    cand_bg[:12, :] = True
    cand_bg[-12:, :] = True
    cand_bg[:, :12] = True
    cand_bg[:, -12:] = True

    labeled, n_bg = label(cand_bg)
    edge_labels = np.unique(
        np.concatenate([labeled[0, :], labeled[-1, :], labeled[:, 0], labeled[:, -1]])
    )
    edge_labels = edge_labels[edge_labels > 0]
    bg_mask = np.isin(labeled, edge_labels)

    # Também remove o vão de fundo cinza/branco preso ENTRE AS PERNAS (abaixo do quadril, faixa central X)
    if not cfg.get("motorized", False):
        leg_gap_zone = (gyn >= 0.66) & (gyn <= 0.96) & (gxn >= 0.38) & (gxn <= 0.62)
        gap_labels = np.unique(labeled[leg_gap_zone])
        gap_labels = gap_labels[gap_labels > 0]
        if len(gap_labels) > 0:
            bg_mask |= np.isin(labeled, gap_labels)

    bg_mask = binary_dilation(bg_mask, iterations=2)
    fg_mask = ~bg_mask

    fg_lbl, n_fg = label(fg_mask)
    if n_fg > 1:
        sizes = np.bincount(fg_lbl.ravel())
        sizes[0] = 0
        min_keep = max(int(h * w * 0.008), 2000)
        keep_ids = np.where(sizes >= min_keep)[0]
        if len(keep_ids) == 0:
            keep_ids = np.array([int(np.argmax(sizes))])
        fg_mask = np.isin(fg_lbl, keep_ids)

    ys, xs = np.where(fg_mask)
    return fg_mask, (int(ys.min()), int(ys.max()), int(xs.min()), int(xs.max()))


def taubin_smooth_region(verts: np.ndarray, indices: np.ndarray, mask: np.ndarray, iterations: int = 3) -> np.ndarray:
    """Suavização Taubin (sem encolhimento) aplicada apenas na região mascarada (cabeça) para acabamento liso vinil Brain Show."""
    v = verts.astype(np.float64).copy()
    tris = indices.reshape(-1, 3)
    n = len(v)
    edges = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]], axis=0)
    src = np.concatenate([edges[:, 0], edges[:, 1]])
    dst = np.concatenate([edges[:, 1], edges[:, 0]])
    deg = np.bincount(src, minlength=n).astype(np.float64)
    deg = np.maximum(deg, 1.0)
    w_mask = mask.astype(np.float64)[:, None]

    for _ in range(iterations):
        for factor in (0.38, -0.39):
            nb_sum = np.zeros_like(v)
            np.add.at(nb_sum, src, v[dst])
            avg = nb_sum / deg[:, None]
            v = v + factor * w_mask * (avg - v)
    return v


def morph_to_brainshow_chibi(verts: np.ndarray, indices: np.ndarray, cfg: dict, img_aspect: float) -> np.ndarray:
    """
    Deforma suavemente a malha 3D adulta para proporções autênticas de boneco vinil Brain Show (Chibi):
    cabeça bem redonda e fofinha, rosto liso sem calombos (Taubin smooth na cabeça), torso compacto,
    pernas curtas e tênis robustos, pés perfeitamente em Y = 0.
    """
    v = verts.astype(np.float64).copy()
    mn = v.min(axis=0)
    mx = v.max(axis=0)
    ext = np.maximum(mx - mn, 1e-6)
    cx = 0.5 * (mn[0] + mx[0])
    v[:, 0] -= cx
    v[:, 1] -= mn[1]

    y_old = np.clip(v[:, 1] / ext[1], 0.0, 1.0)
    target_h = float(cfg["target_h"])

    if cfg.get("motorized", False):
        # Essency motorizado: mantém base/rodas/joystick firmes, compacta torso e arredonda cabeça chibi!
        kn_y_old = np.array([0.00, 0.25, 0.48, 0.62, 0.74, 0.78, 0.89, 1.00])
        kn_y_new = np.array([0.00, 0.24, 0.45, 0.56, 0.67, 0.71, 0.86, 1.00])
        kn_sx    = np.array([1.05, 1.06, 1.08, 1.12, 1.18, 1.28, 1.58, 1.54])
        kn_sz    = np.array([1.02, 1.03, 1.04, 1.08, 1.14, 1.22, 1.48, 1.44])

        fy = PchipInterpolator(kn_y_old, kn_y_new)
        fsx = PchipInterpolator(kn_y_old, kn_sx)
        fsz = PchipInterpolator(kn_y_old, kn_sz)

        head_sel = y_old >= 0.76
        z_head_c = float(np.median(v[head_sel, 2])) if np.any(head_sel) else 0.0
        z_body_c = float(np.median(v[~head_sel, 2])) if np.any(~head_sel) else 0.0
        head_blend = np.clip((y_old - 0.70) / 0.12, 0.0, 1.0)
        head_blend = head_blend * head_blend * (3.0 - 2.0 * head_blend)
        z_pivot = z_body_c * (1.0 - head_blend) + z_head_c * head_blend

        y_new = fy(y_old)
        sx = fsx(y_old)
        sz = fsz(y_old)

        scale_base = target_h / ext[1]
        v_out = np.empty_like(v)
        v_out[:, 0] = v[:, 0] * scale_base * sx
        v_out[:, 1] = y_new * target_h
        v_out[:, 2] = (z_pivot + (v[:, 2] - z_pivot) * sz) * scale_base
        # Suavização suave na cabeça para acabamento liso vinil
        v_out = taubin_smooth_region(v_out, indices, y_old >= 0.77, iterations=3)
    else:
        # 6 personagens em pé: proporção Brain Show redondinha (cabeça ~34% altura, bem larga/redonda!)
        neck_target = float(cfg["neck_frac_img"]) + 0.025  # ~0.66 -> cabeça redonda e não alongada!
        kn_y_old = np.array([0.00, 0.06, 0.26, 0.48, 0.65, 0.79, 0.825, 0.91, 1.00])
        kn_y_new = np.array([0.00, 0.10, 0.21, 0.33, 0.47, 0.61, neck_target, 0.83, 1.00])

        if cfg.get("hair_long", False):
            kn_sx = np.array([1.26, 1.24, 1.18, 1.18, 1.18, 1.30, 1.54, 2.08, 1.98])
            kn_sz = np.array([1.36, 1.32, 1.22, 1.22, 1.22, 1.30, 1.48, 1.90, 1.82])
        else:
            kn_sx = np.array([1.28, 1.25, 1.18, 1.18, 1.16, 1.22, 1.38, 2.26, 2.12])
            kn_sz = np.array([1.38, 1.34, 1.24, 1.24, 1.22, 1.26, 1.36, 2.02, 1.92])

        fy = PchipInterpolator(kn_y_old, kn_y_new)
        fsx = PchipInterpolator(kn_y_old, kn_sx)
        fsz = PchipInterpolator(kn_y_old, kn_sz)

        head_sel = y_old >= 0.83
        z_head_c = float(np.median(v[head_sel, 2])) if np.any(head_sel) else 0.0
        z_body_c = float(np.median(v[~head_sel, 2])) if np.any(~head_sel) else 0.0
        head_blend = np.clip((y_old - 0.77) / 0.09, 0.0, 1.0)
        head_blend = head_blend * head_blend * (3.0 - 2.0 * head_blend)
        z_pivot = z_body_c * (1.0 - head_blend) + z_head_c * head_blend

        y_new = fy(y_old)
        sx = fsx(y_old)
        sz = fsz(y_old)

        scale_base = target_h / ext[1]
        v_out = np.empty_like(v)
        v_out[:, 0] = v[:, 0] * scale_base * sx
        v_out[:, 1] = y_new * target_h
        v_out[:, 2] = (z_pivot + (v[:, 2] - z_pivot) * sz) * scale_base

        cur_w = float(v_out[:, 0].max() - v_out[:, 0].min())
        cur_aspect = cur_w / target_h
        if cur_aspect > 0.1:
            x_fit = float(np.clip(img_aspect / cur_aspect, 0.92, 1.12))
            v_out[:, 0] *= x_fit

        # Suavização Taubin na cabeça para remover relevos antigos (ex.: armação saltada de óculos no Windust)
        smooth_iters = 5 if cfg.get("smooth_face_extra", False) else 3
        v_out = taubin_smooth_region(v_out, indices, y_old >= 0.835, iterations=smooth_iters)

    v_out[:, 0] -= 0.5 * (v_out[:, 0].min() + v_out[:, 0].max())
    v_out[:, 1] -= v_out[:, 1].min()
    v_out[:, 2] -= 0.5 * (v_out[:, 2].min() + v_out[:, 2].max())
    return v_out.astype(np.float32)


def compute_smooth_normals(verts: np.ndarray, indices: np.ndarray) -> np.ndarray:
    """Calcula normais suaves ponderadas pela área dos triângulos."""
    tris = indices.reshape(-1, 3)
    v0 = verts[tris[:, 0]]
    v1 = verts[tris[:, 1]]
    v2 = verts[tris[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0)  # ponderado pela área (2x área)
    vn = np.zeros_like(verts, dtype=np.float64)
    np.add.at(vn, tris[:, 0], fn)
    np.add.at(vn, tris[:, 1], fn)
    np.add.at(vn, tris[:, 2], fn)
    lens = np.linalg.norm(vn, axis=1, keepdims=True)
    lens = np.where(lens < 1e-8, 1.0, lens)
    vn /= lens
    return vn.astype(np.float32)


def build_chibi_atlas(
    img_rgb: np.ndarray,
    fg_mask: np.ndarray,
    bbox: tuple[int, int, int, int],
    cfg: dict,
) -> tuple[Image.Image, dict]:
    """
    Atlas 1024x1024 otimizado para proporções Chibi Brain Show:
    - Faixa Superior (0..448 px, v ∈ [0.00 .. 0.4375]): Panorama 360° cilíndrico da cabeça chibi.
    - Faixa Inferior (458..1024 px, v ∈ [0.447 .. 1.00]): Corpo limpo sem halo cinza.
    """
    y0, y1, x0, x1 = bbox
    crop_img = img_rgb[y0 : y1 + 1, x0 : x1 + 1]
    crop_fg = fg_mask[y0 : y1 + 1, x0 : x1 + 1]

    fg_core = binary_erosion(crop_fg, iterations=4)
    _, ni_core = distance_transform_edt(~fg_core, return_indices=True)
    front_pure = crop_img[ni_core[0], ni_core[1]].copy()
    front_pure[fg_core] = crop_img[fg_core]
    fringe = crop_fg & (~fg_core)
    front_pure[fringe] = crop_img[ni_core[0][fringe], ni_core[1][fringe]]

    W, H = 1024, 1024
    HEAD_BAND_H = 448  # v = 0.000 .. 0.4375 (alta resolução para o rosto chibi gigante!)
    BODY_Y0 = 458      # 10px de margem contra mipmap bleeding
    BODY_H = H - BODY_Y0

    full_pil = Image.fromarray(front_pure, "RGB").resize((W, H), Image.Resampling.LANCZOS)
    mask_pil = Image.fromarray((crop_fg.astype(np.uint8) * 255), "L").resize((W, H), Image.Resampling.NEAREST)
    full_arr = np.array(full_pil, dtype=np.float32)
    mask_arr = np.array(mask_pil) > 127

    neck_frac = float(cfg["neck_frac_img"])
    neck_row_full = int((1.0 - neck_frac) * H)

    # Mede o centro e meia-largura reais da cabeça chibi na foto frontal
    head_rgb = full_arr[:neck_row_full, :]
    head_sat = head_rgb.max(axis=2) - head_rgb.min(axis=2)
    head_luma = head_rgb.mean(axis=2)
    real_head = mask_arr[:neck_row_full, :] & ((head_sat > 14.0) | (head_luma < 160.0))
    hys, hxs = np.where(real_head)
    central = hxs[(hxs >= int(W * 0.18)) & (hxs <= int(W * 0.82))]
    if len(central) > 100:
        hxs = central
    head_x_ctr = float(hxs.mean()) if len(hxs) > 0 else W * 0.5
    head_x_half = max(float(np.percentile(hxs, 97) - np.percentile(hxs, 3)) * 0.5, 110.0) if len(hxs) > 0 else 210.0

    hair_col = np.array(cfg["hair_color"], dtype=np.float32)
    skin_col = np.array(cfg["skin_color"], dtype=np.float32)

    u_grid = np.linspace(0.0, 1.0, W, endpoint=False)
    theta_grid = (u_grid - 0.5) * 2.0 * math.pi  # [-pi, +pi]
    abs_th = np.abs(theta_grid)

    strand = (
        4.0 * np.sin(theta_grid * 40.0 + 0.4)
        + 2.8 * np.sin(theta_grid * 80.0 + 1.7)
        + 1.8 * np.cos(theta_grid * 140.0)
    )[None, :, None]
    y_norm = np.linspace(0.0, 1.0, HEAD_BAND_H)[:, None, None]
    hair_shade = 1.08 - 0.16 * y_norm
    side_back_bg = np.clip(hair_col[None, None, :] * hair_shade + strand, 14, 245)

    hair_line = float(cfg.get("hair_line_frac", 0.45))
    y_2d = np.linspace(0.0, 1.0, HEAD_BAND_H)[:, None]
    th_2d = abs_th[None, :]

    back_t = np.clip((th_2d - math.radians(55.0)) / math.radians(65.0), 0.0, 1.0)
    back_t = back_t * back_t * (3.0 - 2.0 * back_t)
    hair_bottom_y = hair_line * (1.0 - back_t) + (0.95 if cfg.get("hair_long", False) else 0.78) * back_t

    skin_alpha = np.clip((y_2d - (hair_bottom_y - 0.06)) / 0.12, 0.0, 1.0)
    skin_alpha = skin_alpha * skin_alpha * (3.0 - 2.0 * skin_alpha)
    skin_shaded = skin_col[None, None, :] * (0.97 - 0.07 * back_t[..., None])
    side_back_bg = side_back_bg * (1.0 - skin_alpha[..., None]) + skin_shaded * skin_alpha[..., None]

    # Headset preto do Fainho nas laterais + arco superior
    if cfg.get("has_headset", False):
        ear_cup = (
            np.exp(-((th_2d - math.radians(90.0)) / math.radians(20.0)) ** 2)
            * np.exp(-((y_2d - 0.50) / 0.24) ** 2)
        )
        headband = np.exp(-((y_2d - 0.07) / 0.07) ** 2) * np.exp(-((th_2d - math.radians(90.0)) / math.radians(60.0)) ** 2)
        hs_mask = np.clip(ear_cup * 0.96 + headband * 0.88, 0.0, 0.96)[..., None]
        hs_col = np.array([30.0, 30.0, 34.0])[None, None, :]
        side_back_bg = side_back_bg * (1.0 - hs_mask) + hs_col * hs_mask

    # Projeta o rosto frontal Brain Show nítido no cone frontal |theta| <= 76° via sin(theta)
    src_y = np.clip(y_2d * float(neck_row_full + 10), 0.0, H - 1.001)
    sin_th = np.sin(np.clip(theta_grid, -math.pi * 0.48, math.pi * 0.48))[None, :]
    src_x = np.clip(head_x_ctr + sin_th * (head_x_half * 1.03), 0.0, W - 1.001)

    x0_i = np.floor(src_x).astype(np.int32)
    y0_i = np.floor(src_y).astype(np.int32)
    x1_i = np.minimum(x0_i + 1, W - 1)
    y1_i = np.minimum(y0_i + 1, H - 1)
    fx = (src_x - x0_i)[..., None]
    fy = (src_y - y0_i)[..., None]
    face_sample = (
        full_arr[y0_i, x0_i] * (1.0 - fx) * (1.0 - fy)
        + full_arr[y0_i, x1_i] * fx * (1.0 - fy)
        + full_arr[y1_i, x0_i] * (1.0 - fx) * fy
        + full_arr[y1_i, x1_i] * fx * fy
    )

    front_fade = 1.0 - np.clip((th_2d - math.radians(58.0)) / math.radians(24.0), 0.0, 1.0)
    front_fade = front_fade * front_fade * (3.0 - 2.0 * front_fade)
    head_pano = side_back_bg * (1.0 - front_fade[..., None]) + face_sample * front_fade[..., None]
    head_pano_u8 = np.clip(head_pano, 0, 255).astype(np.uint8)

    body_pil = Image.fromarray(front_pure, "RGB").resize((W, BODY_H), Image.Resampling.LANCZOS)

    atlas = Image.new("RGB", (W, H), tuple(int(c) for c in skin_col))
    atlas.paste(Image.fromarray(head_pano_u8, "RGB"), (0, 0))
    atlas.paste(body_pil, (0, BODY_Y0))

    # Faixa limpa de couro escuro fosco no espaço de margem (y = HEAD_BAND_H .. BODY_Y0) para encosto traseiro da cadeira motorizada do Essency
    if cfg.get("motorized", False):
        chair_strip = Image.new("RGB", (W, BODY_Y0 - HEAD_BAND_H), (34, 36, 40))
        atlas.paste(chair_strip, (0, HEAD_BAND_H))

    meta = {
        "head_v_max": (HEAD_BAND_H - 4) / float(H),
        "chair_v": (HEAD_BAND_H + (BODY_Y0 - HEAD_BAND_H) * 0.5) / float(H),
        "body_v_min": (BODY_Y0 + 2) / float(H),
        "body_v_max": (H - 2) / float(H),
        "neck_frac": (neck_frac + 0.025) if not cfg.get("motorized", False) else neck_frac,
        "motorized": bool(cfg.get("motorized", False)),
    }
    return atlas, meta


def split_and_assign_uvs(
    verts: np.ndarray,
    normals: np.ndarray,
    indices: np.ndarray,
    meta: dict,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Atribui UVs 360° cilíndricos na cabeça chibi (emenda só na nuca ±180°) e corpo limpo."""
    tris = indices.reshape(-1, 3)
    y_min = float(verts[:, 1].min())
    y_max = float(verts[:, 1].max())
    x_min = float(verts[:, 0].min())
    x_max = float(verts[:, 0].max())
    h_span = max(y_max - y_min, 1e-5)
    w_span = max(x_max - x_min, 1e-5)

    neck_frac = float(meta["neck_frac"])
    neck_y = y_min + neck_frac * h_span

    head_v = verts[verts[:, 1] >= neck_y]
    head_cx = float(np.median(head_v[:, 0])) if len(head_v) else 0.0
    head_cz = float(np.median(head_v[:, 2])) if len(head_v) else 0.0

    tri_xc = verts[tris, 0].mean(axis=1)
    tri_yc = verts[tris, 1].mean(axis=1)
    tri_zc = verts[tris, 2].mean(axis=1)
    is_head_tri = tri_yc >= neck_y
    is_motorized = bool(meta.get("motorized", False))
    chair_v = float(meta.get("chair_v", 0.442))

    # No Essency motorizado, todo o encosto traseiro e laterais traseiras da cadeira usam couro escuro fosco limpo!
    is_backrest_tri = (
        is_motorized
        & (~is_head_tri)
        & (tri_yc > y_min + 0.36 * h_span)
        & ((tri_zc < -0.09) | ((tri_zc < -0.015) & (np.abs(tri_xc) > 0.16)))
    )

    head_v_max = float(meta["head_v_max"])
    body_v_min = float(meta["body_v_min"])
    body_v_max = float(meta["body_v_max"])
    head_span_y = max(y_max - neck_y, 1e-4)

    out_pos: list[np.ndarray] = []
    out_nrm: list[np.ndarray] = []
    out_uv: list[tuple[float, float]] = []
    out_idx: list[int] = []

    body_map: dict[int, int] = {}
    chair_map: dict[int, int] = {}
    head_map: dict[tuple[int, int], int] = {}

    for ti in range(len(tris)):
        i0, i1, i2 = int(tris[ti, 0]), int(tris[ti, 1]), int(tris[ti, 2])
        if is_backrest_tri[ti]:
            for vi in (i0, i1, i2):
                ni = chair_map.get(vi)
                if ni is None:
                    ni = len(out_pos)
                    chair_map[vi] = ni
                    out_pos.append(verts[vi])
                    out_nrm.append(normals[vi])
                    out_uv.append((0.5, chair_v))
                out_idx.append(ni)
        elif not is_head_tri[ti]:
            for vi in (i0, i1, i2):
                ni = body_map.get(vi)
                if ni is None:
                    ni = len(out_pos)
                    body_map[vi] = ni
                    p = verts[vi]
                    out_pos.append(p)
                    out_nrm.append(normals[vi])
                    u = float(np.clip((p[0] - x_min) / w_span, 0.002, 0.998))
                    v_norm = float(np.clip((y_max - p[1]) / h_span, 0.0, 1.0))
                    v_atlas = body_v_min + v_norm * (body_v_max - body_v_min)
                    out_uv.append((u, v_atlas))
                out_idx.append(ni)
        else:
            us_raw = []
            for vi in (i0, i1, i2):
                p = verts[vi]
                th = math.atan2(float(p[0]) - head_cx, float(p[2]) - head_cz)
                us_raw.append(th / (2.0 * math.pi) + 0.5)
            crosses_seam = (max(us_raw) - min(us_raw)) > 0.5
            for k, vi in enumerate((i0, i1, i2)):
                u_val = us_raw[k]
                wrap_flag = 0
                if crosses_seam and u_val < 0.5:
                    u_val += 1.0
                    wrap_flag = 1
                key = (vi, wrap_flag)
                ni = head_map.get(key)
                if ni is None:
                    ni = len(out_pos)
                    head_map[key] = ni
                    p = verts[vi]
                    out_pos.append(p)
                    out_nrm.append(normals[vi])
                    v_head = float(np.clip((y_max - p[1]) / head_span_y, 0.0, 1.0))
                    v_atlas = 0.003 + v_head * (head_v_max - 0.006)
                    out_uv.append((float(u_val), v_atlas))
                out_idx.append(ni)

    return (
        np.asarray(out_pos, dtype=np.float32),
        np.asarray(out_nrm, dtype=np.float32),
        np.asarray(out_uv, dtype=np.float32),
        np.asarray(out_idx, dtype=np.uint32),
    )


def detect_chibi_landmarks(verts: np.ndarray, cfg: dict) -> dict:
    """Detecta os 20 marcos anatômicos Mixamo diretamente na malha chibi (altura ~1.52 m)."""
    H = float(verts[:, 1].max() - verts[:, 1].min())
    neck_y = float(cfg["neck_frac_img"]) * H

    # Pernas curtas chibi (joelhos ~0.18*H, tornozelos ~0.07*H)
    knee_y = 0.18 * H
    ankle_y = 0.07 * H
    hips_y = 0.32 * H
    upleg_y = 0.29 * H

    knee_band = verts[(verts[:, 1] > knee_y - 0.04 * H) & (verts[:, 1] < knee_y + 0.04 * H) & (verts[:, 0] > 0.02)]
    knee_x = float(np.median(knee_band[:, 0])) if len(knee_band) > 10 else 0.095
    knee_z = float(np.median(knee_band[:, 2])) if len(knee_band) > 10 else 0.0

    ankle_band = verts[(verts[:, 1] > ankle_y - 0.03 * H) & (verts[:, 1] < ankle_y + 0.03 * H) & (verts[:, 0] > 0.02)]
    ankle_x = float(np.median(ankle_band[:, 0])) if len(ankle_band) > 10 else knee_x
    ankle_z = float(np.median(ankle_band[:, 2])) if len(ankle_band) > 10 else knee_z

    # Braços chibi (abaixo do pescoço e acima dos joelhos, X > 0.18)
    arm_pts = []
    for xs in (0.20, 0.26, 0.33, 0.40):
        sl = verts[(np.abs(verts[:, 0] - xs) < 0.035) & (verts[:, 1] > 0.26 * H) & (verts[:, 1] < neck_y - 0.02 * H)]
        if len(sl) >= 5:
            arm_pts.append((float(sl[:, 0].mean()), float(sl[:, 1].mean()), float(sl[:, 2].mean())))

    shldr_x = 0.205
    shldr_y_default = 0.56 * H
    if len(arm_pts) >= 2:
        p0, p1 = arm_pts[0], arm_pts[-1]
        arm_dir_l = ar.v_norm(ar.v_sub(p1, p0))
        if arm_dir_l[0] < 0.2:
            arm_dir_l = ar.v_norm((0.68, -0.73, 0.04))
        t_sh = (shldr_x - p0[0]) / max(0.05, arm_dir_l[0])
        sh_est = ar.v_add(p0, ar.v_scale(arm_dir_l, t_sh))
        shldr_l = (
            shldr_x,
            max(0.51 * H, min(0.60 * H, sh_est[1])),
            max(-0.05, min(0.03, sh_est[2])),
        )
    else:
        arm_dir_l = ar.v_norm((0.68, -0.73, 0.04))
        shldr_l = (shldr_x, shldr_y_default, -0.01)

    arm_verts = verts[(verts[:, 0] > 0.20) & (verts[:, 1] > 0.26 * H) & (verts[:, 1] < neck_y)]
    if len(arm_verts) > 10:
        rel = arm_verts - np.array(shldr_l, dtype=np.float32)
        projs = rel @ np.array(arm_dir_l, dtype=np.float32)
        max_reach = float(np.percentile(projs, 97))
    else:
        max_reach = 0.42
    upper_len = max(0.14, min(0.24, max_reach * 0.44))
    fore_len = max(0.13, min(0.22, max_reach * 0.38))

    elbow_l = ar.v_add(shldr_l, ar.v_scale(arm_dir_l, upper_len))
    wrist_l = ar.v_add(elbow_l, ar.v_scale(arm_dir_l, fore_len))

    shldr_r = (-shldr_l[0], shldr_l[1], shldr_l[2])
    elbow_r = (-elbow_l[0], elbow_l[1], elbow_l[2])
    wrist_r = (-wrist_l[0], wrist_l[1], wrist_l[2])
    arm_dir_r = (-arm_dir_l[0], arm_dir_l[1], arm_dir_l[2])
    hip_x = max(0.075, min(0.125, knee_x * 0.85))

    return {
        "H": H,
        "hips_y": hips_y,
        "spine_y": 0.39 * H,
        "spine1_y": 0.46 * H,
        "spine2_y": 0.53 * H,
        "neck_y": neck_y - 0.02 * H,
        "head_y": neck_y + 0.04 * H,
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
        "upleg_y": upleg_y,
        "knee_l": (knee_x, knee_y, knee_z),
        "ankle_l": (ankle_x, ankle_y, ankle_z),
        "knee_r": (-knee_x, knee_y, knee_z),
        "ankle_r": (-ankle_x, ankle_y, ankle_z),
    }


def compute_chibi_skin_weights(verts: np.ndarray, lm: dict) -> tuple[bytes, bytes]:
    """Pesos de skinning limpos calibrados para proporções Chibi (cabeça grande 100% no Head bone)."""
    H = lm["H"]
    sh_l = lm["shldr_l"]
    sh_r = lm["shldr_r"]
    dir_l = lm["arm_dir_l"]
    dir_r = lm["arm_dir_r"]
    ul = lm["upper_len"]
    fl = lm["fore_len"]

    armpit_x = sh_l[0] + 0.015
    armpit_y = sh_l[1] - 0.095
    neck_y = lm["neck_y"]
    head_y = lm["head_y"]
    hips_y = lm["hips_y"]
    knee_y = lm["knee_l"][1]
    ankle_y = lm["ankle_l"][1]
    crotch_y = hips_y + 0.015

    joints_buf = bytearray(len(verts) * 4)
    weights_buf = bytearray(len(verts) * 16)

    for idx, p in enumerate(verts):
        vx, vy, vz = float(p[0]), float(p[1]), float(p[2])
        jw: list[tuple[int, float]] = []

        if vy >= neck_y + 0.02:
            if vy < head_y:
                t = (vy - neck_y) / max(0.01, head_y - neck_y)
                jw = [(4, 1.0 - t), (5, t)]
            else:
                jw = [(5, 1.0)]
        elif vy < crotch_y and abs(vx) < armpit_x + 0.07:
            is_left = vx >= 0.0
            b_up = 14 if is_left else 17
            b_lo = 15 if is_left else 18
            b_ft = 16 if is_left else 19
            if vy < ankle_y:
                t = max(0.0, min(1.0, (vy - (ankle_y - 0.04)) / 0.05))
                jw = [(b_ft, 1.0 - t), (b_lo, t)]
            elif vy < knee_y:
                t = max(0.0, min(1.0, (vy - (knee_y - 0.045)) / 0.09))
                jw = [(b_lo, 1.0 - t), (b_up, t)]
            else:
                t = max(0.0, min(1.0, (vy - (crotch_y - 0.055)) / 0.07))
                jw = [(b_up, 1.0 - t), (0, t)]
        elif abs(vx) > armpit_x and vy > 0.25 * H and vy < neck_y + 0.02 and (vy > armpit_y or abs(vx) > armpit_x + 0.055):
            is_left = vx > 0.0
            sh = sh_l if is_left else sh_r
            dr = dir_l if is_left else dir_r
            b_sh = 6 if is_left else 10
            b_ar = 7 if is_left else 11
            b_fa = 8 if is_left else 12
            b_hd = 9 if is_left else 13
            proj = ar.v_dot((vx - sh[0], vy - sh[1], vz - sh[2]), dr)
            if proj < 0.04:
                t = max(0.0, min(1.0, (proj + 0.03) / 0.07))
                jw = [(b_sh, 1.0 - t), (b_ar, t)]
            elif proj < ul:
                t = max(0.0, min(1.0, (proj - (ul - 0.045)) / 0.09))
                jw = [(b_ar, 1.0 - t), (b_fa, t)]
            elif proj < ul + fl:
                t = max(0.0, min(1.0, (proj - (ul + fl - 0.04)) / 0.08))
                jw = [(b_fa, 1.0 - t), (b_hd, t)]
            else:
                jw = [(b_hd, 1.0)]
        else:
            ys_bones = [
                (lm["hips_y"], 0),
                (lm["spine_y"], 1),
                (lm["spine1_y"], 2),
                (lm["spine2_y"], 3),
                (lm["neck_y"], 4),
            ]
            if vy <= ys_bones[0][0]:
                jw = [(0, 1.0)]
            elif vy >= ys_bones[-1][0]:
                jw = [(4, 1.0)]
            else:
                for k in range(len(ys_bones) - 1):
                    y0_b, b0 = ys_bones[k]
                    y1_b, b1 = ys_bones[k + 1]
                    if y0_b <= vy <= y1_b:
                        t = (vy - y0_b) / max(1e-4, y1_b - y0_b)
                        jw = [(b0, 1.0 - t), (b1, t)]
                        break

        tot = sum(w for _, w in jw) or 1.0
        jw = [(j, w / tot) for j, w in jw if w > 1e-5][:4]
        while len(jw) < 4:
            jw.append((0, 0.0))
        struct.pack_into("<4B", joints_buf, idx * 4, jw[0][0], jw[1][0], jw[2][0], jw[3][0])
        struct.pack_into("<4f", weights_buf, idx * 16, jw[0][1], jw[1][1], jw[2][1], jw[3][1])

    return bytes(joints_buf), bytes(weights_buf)


def write_brainshow_glb(
    out_path: Path,
    pos: np.ndarray,
    nrm: np.ndarray,
    uv: np.ndarray,
    idx: np.ndarray,
    atlas: Image.Image,
    cfg: dict,
) -> None:
    """Grava GLB 2.0 completo com convenção Mixamo/Blender Armature (+90° X e arm_scale) nos 6 em pé."""
    jpg_io = io.BytesIO()
    atlas.save(jpg_io, format="JPEG", quality=93, optimize=True)
    jpg_bytes = jpg_io.getvalue()

    buf = bytearray()
    bvs: list[dict] = []
    accs: list[dict] = []

    def add_bv(raw: bytes, target: int | None = None) -> int:
        while len(buf) % 4 != 0:
            buf.append(0)
        off = len(buf)
        buf.extend(raw)
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(raw)}
        if target is not None:
            bv["target"] = target
        bvs.append(bv)
        return len(bvs) - 1

    # 0: POSITION
    bv_pos = add_bv(pos.astype(np.float32).tobytes(), 34962)
    accs.append({
        "bufferView": bv_pos,
        "componentType": 5126,
        "count": len(pos),
        "type": "VEC3",
        "min": pos.min(axis=0).astype(float).tolist(),
        "max": pos.max(axis=0).astype(float).tolist(),
    })
    acc_pos = len(accs) - 1

    # 1: NORMAL
    bv_nrm = add_bv(nrm.astype(np.float32).tobytes(), 34962)
    accs.append({"bufferView": bv_nrm, "componentType": 5126, "count": len(nrm), "type": "VEC3"})
    acc_nrm = len(accs) - 1

    # 2: TEXCOORD_0
    bv_uv = add_bv(uv.astype(np.float32).tobytes(), 34962)
    accs.append({"bufferView": bv_uv, "componentType": 5126, "count": len(uv), "type": "VEC2"})
    acc_uv = len(accs) - 1

    # 3: INDICES
    bv_idx = add_bv(idx.astype(np.uint32).tobytes(), 34963)
    accs.append({"bufferView": bv_idx, "componentType": 5125, "count": len(idx), "type": "SCALAR"})
    acc_idx = len(accs) - 1

    attrs = {"POSITION": acc_pos, "NORMAL": acc_nrm, "TEXCOORD_0": acc_uv}

    nodes: list[dict] = []
    skins: list[dict] = []

    if not cfg.get("motorized", False):
        lm = detect_chibi_landmarks(pos, cfg)
        bones = ar.build_skeleton_spec(lm)
        j_bytes, w_bytes = compute_chibi_skin_weights(pos, lm)

        bv_j = add_bv(j_bytes, 34962)
        accs.append({"bufferView": bv_j, "componentType": 5121, "count": len(pos), "type": "VEC4"})
        attrs["JOINTS_0"] = len(accs) - 1

        bv_w = add_bv(w_bytes, 34962)
        accs.append({"bufferView": bv_w, "componentType": 5126, "count": len(pos), "type": "VEC4"})
        attrs["WEIGHTS_0"] = len(accs) - 1

        # Convenção exata Mixamo/Blender Armature (+90° em X, escala 1.0 -> altura real 1.52m no Godot!)
        arm_q = (0.70710678, 0.0, 0.0, 0.70710678)
        arm_scale = 1.0
        inv_s = 1.0

        ibm_floats: list[float] = []
        for _, _, _, _, a_pos, a_basis in bones:
            mat = ar.make_rigid_inv_mat4_col_major(a_basis[0], a_basis[1], a_basis[2], a_pos)
            for ci in range(4):
                for ri in range(3):
                    mat[ci * 4 + ri] *= inv_s
            ibm_floats.extend(mat)
        bv_ibm = add_bv(struct.pack(f"<{len(ibm_floats)}f", *ibm_floats))
        accs.append({"bufferView": bv_ibm, "componentType": 5126, "count": len(bones), "type": "MAT4"})
        acc_ibm = len(accs) - 1

        # Nó 0 = Character Root, Nó 1 = Armature (+90° X, arm_scale), Nós 2..21 = Bones, Nó 22 = ChibiMesh
        joint_base_idx = 2
        mesh_node_idx = joint_base_idx + len(bones)

        joint_world_q = [ar.basis_to_quat(b[3][0], b[3][1], b[3][2]) for b in bones]
        joint_world_p = [b[2] for b in bones]

        bone_nodes: list[dict] = []
        for bi, (bname, p_bi, t_pos, _, _, _) in enumerate(bones):
            if p_bi < 0:
                l_pos = ar.v_scale(ar.q_rot(ar.q_conj(arm_q), t_pos), inv_s)
                l_q = ar.q_mul(ar.q_conj(arm_q), joint_world_q[bi])
            else:
                pq = joint_world_q[p_bi]
                pp = joint_world_p[p_bi]
                l_pos = ar.v_scale(ar.q_rot(ar.q_conj(pq), ar.v_sub(t_pos, pp)), inv_s)
                l_q = ar.q_mul(ar.q_conj(pq), joint_world_q[bi])
            bn = {
                "name": bname,
                "translation": [round(float(l_pos[0]), 6), round(float(l_pos[1]), 6), round(float(l_pos[2]), 6)],
                "rotation": [round(float(l_q[0]), 6), round(float(l_q[1]), 6), round(float(l_q[2]), 6), round(float(l_q[3]), 6)],
            }
            children = [joint_base_idx + ci for ci, b2 in enumerate(bones) if b2[1] == bi]
            if children:
                bn["children"] = children
            bone_nodes.append(bn)

        nodes = [
            {"name": "Character", "children": [1, mesh_node_idx]},
            {
                "name": "Armature",
                "rotation": [round(arm_q[0], 7), 0.0, 0.0, round(arm_q[3], 7)],
                "scale": [round(arm_scale, 6), round(arm_scale, 6), round(arm_scale, 6)],
                "children": [joint_base_idx],
            },
            *bone_nodes,
            {"name": "ChibiMesh", "mesh": 0, "skin": 0},
        ]
        skins = [{
            "name": "MixamoChibiSkin",
            "inverseBindMatrices": acc_ibm,
            "skeleton": joint_base_idx,
            "joints": list(range(joint_base_idx, joint_base_idx + len(bones))),
        }]
    else:
        nodes = [{"name": "EssencyMotorizedChibi", "mesh": 0}]

    # Textura embutida
    bv_img = add_bv(jpg_bytes)

    while len(buf) % 4 != 0:
        buf.append(0)

    gltf: dict = {
        "asset": {"version": "2.0", "generator": "ShowDoBuiu-BrainShow-Chibi-3D-v1"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes,
        "meshes": [{"name": "CharacterChibi", "primitives": [{"attributes": attrs, "indices": acc_idx, "material": 0}]}],
        "materials": [{
            "name": "BrainShowVinylMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "metallicFactor": 0.0,
                "roughnessFactor": 0.72,
            },
            "doubleSided": False,
        }],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 33071}],
        "images": [{"bufferView": bv_img, "mimeType": "image/jpeg"}],
        "accessors": accs,
        "bufferViews": bvs,
        "buffers": [{"byteLength": len(buf)}],
    }
    if skins:
        gltf["skins"] = skins

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(buf)
    out = bytearray()
    out.extend(struct.pack("<III", 0x46546C67, 2, total_len))
    out.extend(struct.pack("<II", len(json_bytes), 0x4E4F534A))
    out.extend(json_bytes)
    out.extend(struct.pack("<II", len(buf), 0x004E4942))
    out.extend(buf)
    out_path.write_bytes(bytes(out))


def process_character(name: str, cfg: dict) -> None:
    src_glb = CONTESTANTS_DIR / f"{name}-custom.glb"
    out_glb = CONTESTANTS_DIR / f"{name}-brainshow.glb"
    src_img_path = PACK_IMG_DIR / cfg["img"]

    # 1. Atualiza retrato oficial com a arte Brain Show
    PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
    img_pil = Image.open(src_img_path).convert("RGB")
    img_pil.save(PORTRAITS_DIR / f"{name}.jpg", format="JPEG", quality=92, optimize=True)

    # 2. Lê malha base e solda vértices
    gltf, bin_chunk = read_glb(src_glb)
    prim = gltf["meshes"][0]["primitives"][0]
    verts_raw = read_accessor_np(gltf, bin_chunk, prim["attributes"]["POSITION"])
    idx_raw = read_accessor_np(gltf, bin_chunk, prim["indices"]).astype(np.uint32)
    verts_w, idx_w = weld_mesh(verts_raw, idx_raw)

    # 3. Extrai foreground limpo da ilustração Brain Show
    img_rgb = np.array(img_pil)
    fg_mask, bbox = extract_clean_foreground(img_rgb, cfg)
    y0, y1, x0, x1 = bbox
    img_aspect = float(x1 - x0) / max(1.0, float(y1 - y0))

    # 4. Deforma a malha 3D para proporções Brain Show Chibi + recalcula normais suaves
    verts_chibi = morph_to_brainshow_chibi(verts_w, idx_w, cfg, img_aspect)
    normals_chibi = compute_smooth_normals(verts_chibi, idx_w)

    # 5. Constrói Atlas 1024x1024 (Panorama 360° da cabeça chibi + corpo limpo) e UVs
    atlas, meta = build_chibi_atlas(img_rgb, fg_mask, bbox, cfg)
    pos_out, nrm_out, uv_out, idx_out = split_and_assign_uvs(verts_chibi, normals_chibi, idx_w, meta)

    # 6. Grava GLB 2.0 completo (com auto-rig Mixamo chibi nos 6 em pé)
    write_brainshow_glb(out_glb, pos_out, nrm_out, uv_out, idx_out, atlas, cfg)

    mn = pos_out.min(axis=0)
    mx = pos_out.max(axis=0)
    ext = mx - mn
    print(
        f"[OK] {name:8s} -> {out_glb.name:22s} | verts={len(pos_out):6d} | "
        f"H={ext[1]:.2f}m W={ext[0]:.2f}m D={ext[2]:.2f}m (Ymin={mn[1]:.4f}) | "
        f"{'MOTORIZADO' if cfg.get('motorized') else 'MIXAMO-20'}"
    )


def main() -> None:
    assert PACK_IMG_DIR.exists(), f"Pasta não encontrada: {PACK_IMG_DIR}"
    for name, cfg in CHARACTERS.items():
        process_character(name, cfg)
    print("\nTodos os 7 bonecos 3D estilo Brain Show + 7 retratos foram gerados com sucesso!")


if __name__ == "__main__":
    main()
