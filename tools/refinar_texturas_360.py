#!/usr/bin/env python3
"""
SHOW DO BUIU 3D — Refinador 360° de Texturas e UVs (v2: Cabeça Cilíndrica Contínua Sem Costuras!).

Resolve TODOS os artefatos de textura em close-up macro nos 7 bonecos customizados:
1. Cabeça 360° Cilíndrica Contínua (theta = atan2(x - cx, z - cz)):
   - Rosto frontal (|theta| <= 58°): mapeamento ortográfico exato sin(theta) -> olhos, óculos, nariz e boca 1:1.
   - Têmporas/orelhas/bochechas (58°..95°): transição suave (smoothstep) para pele limpa na metade inferior e
     cabelo natural na metade superior -> ZERO triângulos pretos no nariz/bochecha e ZERO olhos esticados na lateral!
   - Nuca/costas da cabeça (|theta| > 95°): 100% cabelo texturizado natural com transição suave para o pescoço.
   - Única emenda UV escondida no centro exato da nuca (theta = ±180°), onde esquerda e direita são idênticas.
2. Corpo limpo sem halo cinza/branco:
   - Flood-fill adaptativo pelas bordas + proteção explícita da camiseta branca do Remix (zero manchas brancas nos braços!).
   - Erosão de 4 px antes da dilatação pura -> ZERO borda cinza em Windust, Buiu, Fainho, Essency, Juju, Nynxy e Remix.
3. Preserva 100% do esqueleto Mixamo (20 ossos + skin weights + IBMs) e é 100% idempotente.
"""

from __future__ import annotations

import io
import json
import math
import os
import struct
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import binary_dilation, binary_erosion, distance_transform_edt, label

REPO_ROOT = Path(__file__).resolve().parent.parent
CONTESTANTS_DIR = REPO_ROOT / "assets" / "models" / "contestants"

ZIP_A = Path("/home/antigravity/upload/a98e4e2e-a55e-49c1-ad40-d28f89386f48/modelos_3d_hunyuan_e_apose.zip")
ZIP_B = Path("/home/antigravity/upload/d25ba504-2387-4cf9-93f3-f5d6b0c40077/faltantes_3_essency_nynxy_fainho.zip")

CHARACTERS = {
    "buiu": {
        "zip": ZIP_A,
        "img": "apose_imagens/Buiu_A-pose.jpg",
        "neck_frac": 0.818,
        "hair_color": (34, 28, 24),
        "skin_color": (196, 152, 128),
        "hair_line_frac": 0.42,  # fração de cima pra baixo na cabeça onde cabelo encontra a pele lateral (têmpora)
        "hair_long": False,
        "motorized": False,
    },
    "windust": {
        "zip": ZIP_A,
        "img": "apose_imagens/Windsut_A-pose.jpg",
        "neck_frac": 0.822,
        "hair_color": (36, 28, 24),
        "skin_color": (196, 156, 132),
        "hair_line_frac": 0.44,
        "hair_long": False,
        "bg_diff": 32.0,
        "bg_sat": 24.0,
        "motorized": False,
    },
    "juju": {
        "zip": ZIP_A,
        "img": "apose_imagens/Juju_A-pose.jpg",
        "neck_frac": 0.815,
        "hair_color": (46, 36, 32),
        "skin_color": (218, 178, 156),
        "hair_line_frac": 0.92,
        "hair_long": True,
        "motorized": False,
    },
    "remix": {
        "zip": ZIP_A,
        "img": "apose_imagens/Remix_A-pose.jpg",
        "neck_frac": 0.820,
        "hair_color": (38, 30, 25),
        "skin_color": (198, 154, 130),
        "hair_line_frac": 0.42,
        "hair_long": False,
        "protect_white_torso": True,
        "bg_diff": 26.0,
        "bg_sat": 22.0,
        "motorized": False,
    },
    "nynxy": {
        "zip": ZIP_B,
        "img": "Nynxy_A-pose.jpg",
        "neck_frac": 0.815,
        "hair_color": (162, 68, 28),
        "skin_color": (224, 182, 162),
        "hair_line_frac": 0.95,
        "hair_long": True,
        "motorized": False,
    },
    "fainho": {
        "zip": ZIP_B,
        "img": "Fainho_A-pose.jpg",
        "neck_frac": 0.815,
        "hair_color": (42, 33, 27),
        "skin_color": (205, 164, 142),
        "hair_line_frac": 0.56,  # cabelo cacheado + fone preto nas laterais
        "hair_long": False,
        "has_headset": True,
        "motorized": False,
    },
    "essency": {
        "zip": ZIP_B,
        "img": "Essency_cadeira_motorizada.jpg",
        "neck_frac": 0.775,
        "hair_color": (48, 36, 28),
        "skin_color": (214, 176, 152),
        "hair_line_frac": 0.46,
        "hair_long": False,
        "motorized": True,
    },
}


def extract_clean_foreground(img_rgb: np.ndarray, cfg: dict) -> tuple[np.ndarray, tuple[int, int, int, int]]:
    """Flood-fill adaptativo pelas bordas + proteção do torso branco do Remix -> 0% fundo cinza nos braços/corpo."""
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

    bg_diff = float(cfg.get("bg_diff", 25.0))
    bg_sat = float(cfg.get("bg_sat", 20.0))
    bg_grad = float(cfg.get("bg_grad", 14.0))

    cand_bg = (diff < bg_diff) & (sat < bg_sat) & (grad < bg_grad)

    # Protege a camiseta branca central do Remix contra invasão do flood-fill, mantendo braços/pernas 100% limpos!
    if cfg.get("protect_white_torso", False):
        torso_box = (gyn >= 0.19) & (gyn <= 0.51) & (gxn >= 0.34) & (gxn <= 0.66)
        # Dentro da caixa do torso, exige distância muito menor (não invade a camiseta branca!)
        cand_bg = np.where(torso_box, (diff < 6.5) & (sat < 6.0) & (grad < 4.0), cand_bg)

    cand_bg[:12, :] = True
    cand_bg[-12:, :] = True
    cand_bg[:, :12] = True
    cand_bg[:, -12:] = True

    labeled, _ = label(cand_bg)
    edge_labels = np.unique(
        np.concatenate([labeled[0, :], labeled[-1, :], labeled[:, 0], labeled[:, -1]])
    )
    edge_labels = edge_labels[edge_labels > 0]
    bg_mask = np.isin(labeled, edge_labels)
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


def build_combined_atlas(
    img_rgb: np.ndarray,
    fg_mask: np.ndarray,
    bbox: tuple[int, int, int, int],
    cfg: dict,
) -> tuple[Image.Image, dict]:
    """
    Constrói um Atlas 1024x1024 dividido em 2 faixas verticais limpas:
    - FAIXA SUPERIOR (v ∈ [0.00 .. 0.28], 1024x286 px): Panorama 360° CILÍNDRICO DA CABEÇA!
      * u = 0.50 -> Frente exata (nariz, olhos, boca, óculos)
      * u = 0.34..0.66 -> Rosto frontal completo (theta ∈ [-58°, +58°])
      * u = 0.22..0.34 e 0.66..0.78 -> Transição SUAVE (smoothstep) bochecha/orelha (pele) + têmpora (cabelo)
      * u = 0.00..0.22 e 0.78..1.00 -> Nuca / trás da cabeça 100% cabelo texturizado natural (sem rosto na nuca!)
    - FAIXA INFERIOR (v ∈ [0.29 .. 1.00], 1024x726 px): Corpo limpo (erodido 4px + dilatado com cor pura, 0% cinza!).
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
    HEAD_BAND_H = 288  # v = 0.000 .. 0.28125
    BODY_Y0 = 296      # 8px de margem de segurança contra bleeding entre cabeça e corpo!
    BODY_H = H - BODY_Y0

    # Redimensiona o corpo inteiro (frente limpa) para medir exatamente cabeça vs corpo
    full_pil = Image.fromarray(front_pure, "RGB").resize((W, H), Image.Resampling.LANCZOS)
    mask_pil = Image.fromarray((crop_fg.astype(np.uint8) * 255), "L").resize((W, H), Image.Resampling.NEAREST)
    full_arr = np.array(full_pil, dtype=np.float32)
    mask_arr = np.array(mask_pil) > 127

    neck_frac = float(cfg["neck_frac"])
    neck_row_full = int((1.0 - neck_frac) * H)

    # Mede o retângulo exato da cabeça real na foto frontal (usando pixels de rosto/cabelo reais!)
    head_rgb = full_arr[:neck_row_full, :]
    head_sat = head_rgb.max(axis=2) - head_rgb.min(axis=2)
    head_luma = head_rgb.mean(axis=2)
    real_head = mask_arr[:neck_row_full, :] & ((head_sat > 16.0) | (head_luma < 140.0))
    hys, hxs = np.where(real_head)
    central = hxs[(hxs >= int(W * 0.28)) & (hxs <= int(W * 0.72))]
    if len(central) > 100:
        hxs = central
    head_x_ctr = float(hxs.mean()) if len(hxs) > 0 else W * 0.5
    head_x_half = max(float(np.percentile(hxs, 97) - np.percentile(hxs, 3)) * 0.5, 48.0) if len(hxs) > 0 else 95.0

    # =========================================================================
    # 1. FAIXA SUPERIOR: PANORAMA 360° CILÍNDRICO DA CABEÇA (ZERO COSTURA NO ROSTO!)
    # =========================================================================
    # Colunas u ∈ [0..1] representam theta = (u - 0.5) * 2*pi ∈ [-pi, +pi]
    # theta = 0 -> nariz; |theta| = pi/2 -> orelhas; |theta| = pi -> centro exato da nuca
    hair_col = np.array(cfg["hair_color"], dtype=np.float32)
    skin_col = np.array(cfg["skin_color"], dtype=np.float32)

    # Gera textura suave de cabelo + pele lateral contínua em 360° (periódica em u para zero emenda na nuca!)
    rng = np.random.default_rng(1337)
    u_grid = np.linspace(0.0, 1.0, W, endpoint=False)
    theta_grid = (u_grid - 0.5) * 2.0 * math.pi  # [-pi, +pi]
    abs_th = np.abs(theta_grid)  # [0..pi]

    # Ondulação sutil de fios periódica em 2*pi
    strand = (
        4.5 * np.sin(theta_grid * 48.0 + 0.4)
        + 3.0 * np.sin(theta_grid * 96.0 + 1.7)
        + 2.0 * np.cos(theta_grid * 160.0)
    )[None, :, None]
    y_norm = np.linspace(0.0, 1.0, HEAD_BAND_H)[:, None, None]  # 0=topo da cabeça, 1=base do pescoço
    hair_shade = 1.06 - 0.16 * y_norm
    side_back_bg = np.clip(hair_col[None, None, :] * hair_shade + strand, 12, 245)

    # Na lateral (têmpora/bochecha/orelha: |theta| entre 50° e 110°), metade inferior é pele natural + pescoço!
    hair_line = float(cfg.get("hair_line_frac", 0.44))
    y_2d = np.linspace(0.0, 1.0, HEAD_BAND_H)[:, None]
    th_2d = abs_th[None, :]

    # Linha do cabelo desce suavemente da têmpora (|theta|=60° -> hair_line) até a nuca (|theta|=180° -> 0.80)
    back_t = np.clip((th_2d - math.radians(55.0)) / math.radians(65.0), 0.0, 1.0)
    back_t = back_t * back_t * (3.0 - 2.0 * back_t)
    hair_bottom_y = hair_line * (1.0 - back_t) + (0.94 if cfg.get("hair_long", False) else 0.78) * back_t

    # Transição suave cabelo -> pele abaixo de hair_bottom_y
    skin_alpha = np.clip((y_2d - (hair_bottom_y - 0.06)) / 0.12, 0.0, 1.0)
    skin_alpha = skin_alpha * skin_alpha * (3.0 - 2.0 * skin_alpha)
    # Sombreamento suave na pele lateral (orelha/mandíbula)
    skin_shaded = skin_col[None, None, :] * (0.96 - 0.08 * back_t[..., None])
    side_back_bg = side_back_bg * (1.0 - skin_alpha[..., None]) + skin_shaded * skin_alpha[..., None]

    # Se Fainho tem fone de ouvido preto nas laterais, mantém a concha escura do fone em |theta| ≈ 70°..110°!
    if cfg.get("has_headset", False):
        ear_cup = (
            np.exp(-((th_2d - math.radians(90.0)) / math.radians(18.0)) ** 2)
            * np.exp(-((y_2d - 0.48) / 0.22) ** 2)
        )
        headband = np.exp(-((y_2d - 0.06) / 0.06) ** 2) * np.exp(-((th_2d - math.radians(90.0)) / math.radians(55.0)) ** 2)
        hs_mask = np.clip(ear_cup * 0.95 + headband * 0.85, 0.0, 0.95)[..., None]
        hs_col = np.array([28.0, 28.0, 30.0])[None, None, :]
        side_back_bg = side_back_bg * (1.0 - hs_mask) + hs_col * hs_mask

    # Projeta o ROSTO FRONTAL NÍTIDO no cone frontal |theta| <= 74° usando sin(theta) (projeção ortográfica exata!)
    # Mapeia y_norm [0..1] para linhas [0 .. neck_row_full + 10] da foto frontal limpa
    src_y = np.clip(y_2d * float(neck_row_full + 12), 0.0, H - 1.001)
    # Para o cone frontal, x = head_x_ctr + sin(theta) * head_x_half
    sin_th = np.sin(np.clip(theta_grid, -math.pi * 0.48, math.pi * 0.48))[None, :]
    src_x = np.clip(head_x_ctr + sin_th * (head_x_half * 1.02), 0.0, W - 1.001)

    # Interpolação bilinear rápida na foto frontal limpa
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

    # Mistura SUAVE (smoothstep) do rosto frontal para a lateral/nuca entre 58° e 82° -> ZERO emenda dura!
    front_fade = 1.0 - np.clip((th_2d - math.radians(56.0)) / math.radians(24.0), 0.0, 1.0)
    front_fade = front_fade * front_fade * (3.0 - 2.0 * front_fade)
    head_pano = side_back_bg * (1.0 - front_fade[..., None]) + face_sample * front_fade[..., None]
    head_pano_u8 = np.clip(head_pano, 0, 255).astype(np.uint8)

    # =========================================================================
    # 2. FAIXA INFERIOR: CORPO LIMPO (0% FUNDO CINZA, 100% CORES PURAS DAS ROUPAS!)
    # =========================================================================
    body_pil = Image.fromarray(front_pure, "RGB").resize((W, BODY_H), Image.Resampling.LANCZOS)

    atlas = Image.new("RGB", (W, H), tuple(int(c) for c in skin_col))
    atlas.paste(Image.fromarray(head_pano_u8, "RGB"), (0, 0))
    atlas.paste(body_pil, (0, BODY_Y0))

    meta = {
        "head_v_max": (HEAD_BAND_H - 4) / float(H),
        "body_v_min": (BODY_Y0 + 2) / float(H),
        "body_v_max": (H - 2) / float(H),
        "neck_frac": neck_frac,
    }
    return atlas, meta


def load_glb_full(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    jlen, _ = struct.unpack_from("<II", data, 12)
    gltf = json.loads(data[20 : 20 + jlen].decode("utf-8"))
    blen, _ = struct.unpack_from("<II", data, 20 + jlen)
    bin_blob = data[28 + jlen : 28 + jlen + blen]
    return gltf, bin_blob


def read_accessor(gltf: dict, bin_blob: bytes, acc_idx: int) -> np.ndarray:
    a = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    comp_map = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
    cnt_map = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
    dt = comp_map[a["componentType"]]
    cnt = cnt_map[a["type"]]
    arr = np.frombuffer(bin_blob[off : off + a["count"] * cnt * np.dtype(dt).itemsize], dtype=dt).copy()
    return arr.reshape(-1, cnt) if cnt > 1 else arr


def rebuild_glb_cylindrical_head(glb_path: Path, cfg: dict, atlas_img: Image.Image, meta: dict) -> dict:
    gltf, bin_blob = load_glb_full(glb_path)
    prim = gltf["meshes"][0]["primitives"][0]
    attrs = prim["attributes"]

    verts = read_accessor(gltf, bin_blob, attrs["POSITION"])
    norms = read_accessor(gltf, bin_blob, attrs["NORMAL"])
    indices = read_accessor(gltf, bin_blob, prim["indices"]).astype(np.uint32)
    has_skin = "JOINTS_0" in attrs and "WEIGHTS_0" in attrs
    joints = read_accessor(gltf, bin_blob, attrs["JOINTS_0"]) if has_skin else None
    weights = read_accessor(gltf, bin_blob, attrs["WEIGHTS_0"]) if has_skin else None

    # 100% idempotente: solda eventuais vértices duplicados de costuras anteriores
    key_arr = np.ascontiguousarray(np.concatenate([verts, norms], axis=1))
    key_view = key_arr.view(np.dtype((np.void, key_arr.dtype.itemsize * 6))).ravel()
    _, first_idx, inv_idx = np.unique(key_view, return_index=True, return_inverse=True)
    if len(first_idx) < len(verts):
        verts = verts[first_idx]
        norms = norms[first_idx]
        if has_skin:
            joints = joints[first_idx]
            weights = weights[first_idx]
        indices = inv_idx[indices].astype(np.uint32)

    vmin = verts.min(axis=0)
    vmax = verts.max(axis=0)
    h3 = max(float(vmax[1] - vmin[1]), 1e-5)
    w3 = max(float(vmax[0] - vmin[0]), 1e-5)
    neck_y = float(vmin[1]) + h3 * float(meta["neck_frac"])

    # Centro exato da cabeça em (X, Z) para a projeção cilíndrica 360° perfeita!
    hv = verts[verts[:, 1] > neck_y]
    head_cx = float(hv[:, 0].mean()) if len(hv) > 0 else 0.0
    head_cz = float((np.percentile(hv[:, 2], 5) + np.percentile(hv[:, 2], 95)) * 0.5) if len(hv) > 0 else 0.0

    # 1. UVs do CORPO (faixa inferior do atlas: v ∈ [body_v_min .. body_v_max])
    body_u = np.clip((verts[:, 0] - vmin[0]) / w3, 0.004, 0.996)
    body_v_norm = np.clip(1.0 - (verts[:, 1] - vmin[1]) / h3, 0.0, 1.0)
    body_v = meta["body_v_min"] + body_v_norm * (meta["body_v_max"] - meta["body_v_min"])

    # 2. UVs CILÍNDRICOS 360° DA CABEÇA (faixa superior: v ∈ [0.003 .. head_v_max])
    theta = np.arctan2(verts[:, 0] - head_cx, verts[:, 2] - head_cz)  # [-pi, +pi], 0 = nariz (+Z)
    head_u = 0.5 + theta / (2.0 * math.pi)  # [0..1], 0.5 = nariz, 0/1 = centro exato da nuca
    head_y_top = float(vmax[1])
    head_span_y = max(head_y_top - (neck_y - 0.015 * h3), 0.08)
    head_v_norm = np.clip((head_y_top - verts[:, 1]) / head_span_y, 0.0, 1.0)
    head_v = 0.003 + head_v_norm * (meta["head_v_max"] - 0.003)

    # Classifica cada triângulo em CABEÇA (cy > neck_y) vs CORPO (cy <= neck_y)
    # Na cabeça, também trata o wrap cilíndrico ±180° na nuca duplicando apenas os vértices da linha traseira!
    tris = indices.reshape(-1, 3)
    tri_ctr = (verts[tris[:, 0]] + verts[tris[:, 1]] + verts[tris[:, 2]]) / 3.0
    is_head_tri = tri_ctr[:, 1] > neck_y

    # Constrói nova lista de vértices separando limpo: [Corpo] + [Cabeça] + [Wrap traseiro da cabeça]
    n_base = len(verts)
    head_tri_idx = np.where(is_head_tri)[0]
    head_verts_used = np.unique(tris[head_tri_idx].ravel())

    remap_head = np.full(n_base, -1, dtype=np.int32)
    remap_head[head_verts_used] = np.arange(n_base, n_base + len(head_verts_used), dtype=np.int32)

    new_tris = tris.copy()
    new_tris[head_tri_idx] = remap_head[tris[head_tri_idx]]

    out_verts = [verts, verts[head_verts_used]]
    out_norms = [norms, norms[head_verts_used]]
    out_u = [body_u, head_u[head_verts_used]]
    out_v = [body_v, head_v[head_verts_used]]
    out_joints = [joints, joints[head_verts_used]] if has_skin else None
    out_weights = [weights, weights[head_verts_used]] if has_skin else None

    # Corrige triângulos da nuca que cruzam a linha u=0/u=1 (evita faixa horizontal esticada na nuca!)
    h_u_arr = head_u[head_verts_used]
    ht = new_tris[head_tri_idx] - n_base  # índices locais em head_verts_used
    tu = h_u_arr[ht]  # (Nh, 3)
    cross_seam = (tu.max(axis=1) - tu.min(axis=1)) > 0.5
    if cross_seam.any():
        wrap_v_list = []
        wrap_n_list = []
        wrap_u_list = []
        wrap_vuv_list = []
        wrap_j_list = []
        wrap_w_list = []
        next_vid = n_base + len(head_verts_used)
        wrap_cache: dict[int, int] = {}

        seam_tri_positions = np.where(cross_seam)[0]
        for pos in seam_tri_positions:
            g_tidx = head_tri_idx[pos]
            for corner in range(3):
                vid = int(new_tris[g_tidx, corner])
                local_i = vid - n_base
                u_val = float(h_u_arr[local_i])
                if u_val < 0.25:
                    if local_i not in wrap_cache:
                        orig_i = int(head_verts_used[local_i])
                        wrap_cache[local_i] = next_vid
                        next_vid += 1
                        wrap_v_list.append(verts[orig_i])
                        wrap_n_list.append(norms[orig_i])
                        wrap_u_list.append(u_val + 1.0)
                        wrap_vuv_list.append(float(head_v[orig_i]))
                        if has_skin:
                            wrap_j_list.append(joints[orig_i])
                            wrap_w_list.append(weights[orig_i])
                    new_tris[g_tidx, corner] = wrap_cache[local_i]

        if wrap_v_list:
            out_verts.append(np.array(wrap_v_list, dtype=np.float32))
            out_norms.append(np.array(wrap_n_list, dtype=np.float32))
            out_u.append(np.array(wrap_u_list, dtype=np.float32))
            out_v.append(np.array(wrap_vuv_list, dtype=np.float32))
            if has_skin:
                out_joints.append(np.array(wrap_j_list, dtype=joints.dtype))
                out_weights.append(np.array(wrap_w_list, dtype=np.float32))

    all_verts = np.concatenate(out_verts, axis=0).astype(np.float32)
    all_norms = np.concatenate(out_norms, axis=0).astype(np.float32)
    all_uvs = np.stack([np.concatenate(out_u), np.concatenate(out_v)], axis=1).astype(np.float32)
    all_joints = np.concatenate(out_joints, axis=0) if has_skin else None
    all_weights = np.concatenate(out_weights, axis=0).astype(np.float32) if has_skin else None

    # Compacta removendo vértices não referenciados (ex.: vértices antigos da cabeça que só existem no grupo cabeça)
    used_v, compact_inv = np.unique(new_tris.ravel(), return_inverse=True)
    all_verts = all_verts[used_v]
    all_norms = all_norms[used_v]
    all_uvs = all_uvs[used_v]
    if has_skin:
        all_joints = all_joints[used_v]
        all_weights = all_weights[used_v]
    idx_arr = compact_inv.astype(np.uint32)

    img_buf = io.BytesIO()
    atlas_img.save(img_buf, format="JPEG", quality=93, optimize=True)
    img_bytes = img_buf.getvalue()

    old_ibm_bytes = None
    if has_skin and "skins" in gltf and "inverseBindMatrices" in gltf["skins"][0]:
        ibm_acc = gltf["accessors"][gltf["skins"][0]["inverseBindMatrices"]]
        ibm_bv = gltf["bufferViews"][ibm_acc["bufferView"]]
        off = ibm_bv.get("byteOffset", 0) + ibm_acc.get("byteOffset", 0)
        old_ibm_bytes = bin_blob[off : off + ibm_acc["count"] * 64]

    chunks: list[bytes] = []
    bvs: list[dict] = []
    accessors: list[dict] = []
    blen = 0

    def add_bv(raw: bytes, target: int | None = None) -> int:
        nonlocal blen
        pad = (4 - (len(raw) % 4)) % 4
        off = blen
        chunks.append(raw + b"\x00" * pad)
        blen += len(raw) + pad
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(raw)}
        if target is not None:
            bv["target"] = target
        bvs.append(bv)
        return len(bvs) - 1

    def add_acc(bv_idx: int, comp_type: int, count: int, acc_type: str, min_v=None, max_v=None) -> int:
        acc = {"bufferView": bv_idx, "componentType": comp_type, "count": count, "type": acc_type}
        if min_v is not None:
            acc["min"] = [float(x) for x in min_v]
        if max_v is not None:
            acc["max"] = [float(x) for x in max_v]
        accessors.append(acc)
        return len(accessors) - 1

    pos_acc = add_acc(add_bv(all_verts.tobytes(), 34962), 5126, len(all_verts), "VEC3", all_verts.min(0), all_verts.max(0))
    nrm_acc = add_acc(add_bv(all_norms.tobytes(), 34962), 5126, len(all_norms), "VEC3")
    uv_acc = add_acc(add_bv(all_uvs.tobytes(), 34962), 5126, len(all_uvs), "VEC2")
    new_attrs = {"POSITION": pos_acc, "NORMAL": nrm_acc, "TEXCOORD_0": uv_acc}

    if has_skin:
        j_comp = 5121 if all_joints.dtype == np.uint8 else 5123
        new_attrs["JOINTS_0"] = add_acc(add_bv(all_joints.tobytes(), 34962), j_comp, len(all_joints), "VEC4")
        new_attrs["WEIGHTS_0"] = add_acc(add_bv(all_weights.tobytes(), 34962), 5126, len(all_weights), "VEC4")

    idx_acc = add_acc(add_bv(idx_arr.tobytes(), 34963), 5125, len(idx_arr), "SCALAR")

    if old_ibm_bytes is not None:
        ibm_bv = add_bv(old_ibm_bytes)
        gltf["skins"][0]["inverseBindMatrices"] = add_acc(ibm_bv, 5126, len(old_ibm_bytes) // 64, "MAT4")

    img_bv = add_bv(img_bytes)

    prim["attributes"] = new_attrs
    prim["indices"] = idx_acc
    gltf["bufferViews"] = bvs
    gltf["accessors"] = accessors
    gltf["buffers"] = [{"byteLength": blen}]
    gltf["images"] = [{"bufferView": img_bv, "mimeType": "image/jpeg"}]
    # Sampler REPEAT no eixo S (horizontal) para fechamento 360° perfeito na nuca!
    gltf["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 33071}]
    gltf["textures"] = [{"sampler": 0, "source": 0}]
    gltf["materials"] = [
        {
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "metallicFactor": 0.0,
                "roughnessFactor": 0.85,
            }
        }
    ]

    jb = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    jb += b" " * ((4 - (len(jb) % 4)) % 4)
    bb = b"".join(chunks)
    total = 12 + 8 + len(jb) + 8 + len(bb)
    with open(glb_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(jb), 0x4E4F534A))
        f.write(jb)
        f.write(struct.pack("<II", len(bb), 0x004E4942))
        f.write(bb)

    return {"verts_base": n_base, "verts_final": len(all_verts), "head_tris": int(is_head_tri.sum()), "size_kb": total // 1024}


def main() -> int:
    os.makedirs("/tmp/atlas_v2", exist_ok=True)
    for name, cfg in CHARACTERS.items():
        glb_path = CONTESTANTS_DIR / f"{name}-custom.glb"
        if not glb_path.is_file():
            continue
        with zipfile.ZipFile(cfg["zip"]) as zf:
            img = Image.open(io.BytesIO(zf.read(cfg["img"]))).convert("RGB")
        img_rgb = np.array(img, dtype=np.uint8)
        fg_mask, bbox = extract_clean_foreground(img_rgb, cfg)
        atlas_img, meta = build_combined_atlas(img_rgb, fg_mask, bbox, cfg)
        atlas_img.save(f"/tmp/atlas_v2/{name}_atlas.jpg", quality=90)
        stats = rebuild_glb_cylindrical_head(glb_path, cfg, atlas_img, meta)
        print(
            f"[OK] {name:8s} | verts {stats['verts_base']}->{stats['verts_final']} "
            f"| head_tris={stats['head_tris']} | {stats['size_kb']} KB"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
