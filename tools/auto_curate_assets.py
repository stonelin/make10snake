#!/usr/bin/env python3
"""
1) 对全部 242 张图和 48 条音频做客观质量评分（白底纯净度、是否裁边、居中度、清晰度、饱和度；音频 RMS/峰值/有效时长）
2) 生成关键主力资产的可视化拼图供 AI 人工目视复核
3) 输出初步推荐 selected_assets.json
"""
import glob
import json
import os
import re
from collections import defaultdict
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.environ.get("RAW_ASSETS_DIR", "./raw_assets/v1/make10_snake_v1")
OUT_DIR = os.environ.get("RAW_OUT_DIR", "./raw_assets/v1")
SHEET_DIR = os.path.join(OUT_DIR, "_review_sheets")
os.makedirs(SHEET_DIR, exist_ok=True)

NON_ISOLATED_PREFIXES = ("bg/", "fruits/card_fruit_")


def group_assets():
    groups = defaultdict(list)
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.*"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        ext = os.path.splitext(rel)[1].lower()
        if ext not in (".png", ".flac", ".wav", ".mp3"):
            continue
        m = re.match(r"^(.+)_(v\d+)_\d+_?(\.\w+)$", rel)
        gkey, ver = (m.group(1), m.group(2)) if m else (os.path.splitext(rel)[0], "v1")
        groups[gkey].append({"ver": ver, "rel": rel, "path": path, "ext": ext})
    return groups


def score_image(path: str, gkey: str) -> tuple[float, str]:
    im = Image.open(path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32)
    h, w, _ = arr.shape
    is_bg = any(gkey.startswith(p) for p in NON_ISOLATED_PREFIXES)

    # 清晰度（拉普拉斯梯度方差）
    gray = arr.mean(axis=2)
    gx = np.abs(np.diff(gray, axis=1)).mean()
    gy = np.abs(np.diff(gray, axis=0)).mean()
    sharp = float(gx + gy)

    # 饱和度
    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    sat = float(((mx - mn) / (mx + 1e-5)).mean())

    if is_bg:
        score = sharp * 0.4 + sat * 40.0
        return score, f"清晰{sharp:.1f}/饱和{sat:.2f}"

    # 孤立白底素材：检测非白前景掩码
    fg = (arr < 240).any(axis=2)
    fg_ratio = float(fg.mean())

    # 边缘干净度（外圈 4px 中非白像素越少越好，说明没有被裁切且白底干净）
    border = np.zeros_like(fg)
    border[:4, :] = True
    border[-4:, :] = True
    border[:, :4] = True
    border[:, -4:] = True
    border_dirty = float((fg & border).sum()) / float(border.sum())

    # 居中度与合理占比（理想占比 0.18 ~ 0.68）
    if fg.any():
        ys, xs = np.where(fg)
        cx = float(xs.mean()) / w
        cy = float(ys.mean()) / h
        center_pen = (abs(cx - 0.5) + abs(cy - 0.5)) * 40.0
        # 检测是否贴边裁切
        clip_pen = 0.0
        if ys.min() <= 2 or ys.max() >= h - 3 or xs.min() <= 2 or xs.max() >= w - 3:
            clip_pen = 25.0
    else:
        center_pen = 100.0
        clip_pen = 100.0

    ratio_pen = 0.0
    if fg_ratio < 0.08:
        ratio_pen = 40.0
    elif fg_ratio > 0.78:
        ratio_pen = (fg_ratio - 0.78) * 120.0

    score = 100.0 - border_dirty * 180.0 - clip_pen - center_pen - ratio_pen + min(sharp, 15.0) * 0.6 + sat * 18.0
    note = f"留白{'优' if clip_pen == 0 and border_dirty < 0.01 else '一般'}·占比{int(fg_ratio*100)}%"
    return score, note


def score_audio(path: str, gkey: str) -> tuple[float, str]:
    try:
        import av
        container = av.open(path)
        resampler = av.AudioResampler(format="fltp", layout="stereo", rate=44100)
        chunks = []
        for frame in container.decode(audio=0):
            for rf in resampler.resample(frame):
                chunks.append(rf.to_ndarray())
        container.close()
        if not chunks:
            return -100.0, "空音轨"
        wav = np.concatenate(chunks, axis=1)
        rms = float(np.sqrt(np.mean(wav ** 2)) + 1e-9)
        peak = float(np.max(np.abs(wav)) + 1e-9)
        rms_db = 20.0 * np.log10(rms)
        peak_db = 20.0 * np.log10(peak)
        clipped = float((np.abs(wav) >= 0.995).mean())
        active = float((np.abs(wav).max(axis=0) > 0.02).mean())

        is_bgm = "bgm/" in gkey
        # 惩罚静音或严重爆音
        pen = 0.0
        if rms_db < -38.0:
            pen += 60.0
        if clipped > 0.01:
            pen += clipped * 500.0
        # BGM 希望饱满持续；SFX 希望短促有力不拖泥带水
        if is_bgm:
            score = 80.0 - pen + active * 25.0 - abs(rms_db - (-16.0)) * 1.2
        else:
            # 理想 SFX 有效占比 15% ~ 75%
            dur_fit = 20.0 - abs(active - 0.45) * 35.0
            score = 80.0 - pen + dur_fit - abs(rms_db - (-18.0)) * 1.0
        return score, f"RMS {rms_db:.1f}dB·峰值{peak_db:.1f}dB·有效{int(active*100)}%"
    except Exception as e:
        return 0.0, f"未分析({e})"


def make_sheet(groups, keys, out_name, thumb=180):
    rows = []
    max_cols = 0
    for k in keys:
        if k in groups:
            items = sorted(groups[k], key=lambda x: x["ver"])
            rows.append((k, items))
            max_cols = max(max_cols, len(items))
    if not rows:
        return
    label_w = 240
    pad = 8
    W = label_w + max_cols * (thumb + pad) + pad
    H = len(rows) * (thumb + pad) + pad
    canvas = Image.new("RGB", (W, H), (245, 248, 252))
    draw = ImageDraw.Draw(canvas)
    for r_idx, (k, items) in enumerate(rows):
        y = pad + r_idx * (thumb + pad)
        draw.text((8, y + thumb // 2 - 8), k.split("/")[-1], fill=(20, 30, 50))
        for c_idx, it in enumerate(items):
            x = label_w + c_idx * (thumb + pad)
            im = Image.open(it["path"]).convert("RGB")
            im.thumbnail((thumb, thumb), Image.Resampling.LANCZOS)
            ox = x + (thumb - im.width) // 2
            oy = y + (thumb - im.height) // 2
            canvas.paste(im, (ox, oy))
            draw.rectangle([x, y, x + thumb - 1, y + thumb - 1], outline=(180, 195, 210), width=1)
            draw.text((x + 4, y + 4), it["ver"], fill=(220, 38, 38))
    out_p = os.path.join(SHEET_DIR, out_name)
    canvas.save(out_p, quality=90)
    print(f"SHEET: {out_p} ({W}x{H})")


def main():
    groups = group_assets()
    selected = {}
    notes = {}

    for gkey, items in sorted(groups.items()):
        best = None
        best_score = -1e9
        best_note = ""
        for it in sorted(items, key=lambda x: x["ver"]):
            sc, nt = score_image(it["path"], gkey) if it["ext"] == ".png" else score_audio(it["path"], gkey)
            if sc > best_score:
                best_score = sc
                best = it["rel"]
                best_note = f"{it['ver']} ({nt})"
        selected[gkey] = best
        notes[gkey] = best_note

    with open(os.path.join(OUT_DIR, "selected_assets.json"), "w", encoding="utf-8") as f:
        json.dump(selected, f, ensure_ascii=False, indent=2)
    with open(os.path.join(OUT_DIR, "selection_notes.json"), "w", encoding="utf-8") as f:
        json.dump(notes, f, ensure_ascii=False, indent=2)

    # 生成 4 张核心主力目视复核拼图
    make_sheet(groups, [f"skins/candy_snake/{n}" for n in ["head_happy", "head_open", "head_joy", "head_full", "head_hungry", "head_dizzy", "body_segment", "tail_tip", "skin_card_preview"]], "sheet_candy_snake.png")
    make_sheet(groups, [f"fruits/fruit_{i}" for i in range(1, 10)], "sheet_fruits.png")
    make_sheet(groups, [f"numbers/num_{i}" for i in range(11)] + ["numbers/sym_plus", "numbers/sym_equal", "numbers/sym_question", "ui/logo_make10_snake"], "sheet_numbers_logo.png")
    make_sheet(groups, ["bg/bg_orchard_tile", "bg/bg_menu_hero", "ui/tenframe_basket", "ui/joystick_base", "ui/joystick_knob", "vfx/vfx_burp_bubble", "vfx/vfx_hungry_wave", "vfx/vfx_bonk_star", "vfx/vfx_cloud_shield"], "sheet_ui_bg_vfx.png")

    print(f"SCORED & SELECTED {len(selected)} groups.")
    print("--- AUDIO PICKS ---")
    for k in sorted(notes.keys()):
        if k.startswith("audio/"):
            print(f"  {k}: {notes[k]}")


if __name__ == "__main__":
    main()
