import pathlib
#!/usr/bin/env python3
"""
一键本机后处理与入库脚本：
1. 读取 selected_assets.json
2. 孤立白底 PNG -> 外围漫水填充抠透明通道（保护内部白色高光/眼睛/数字填充）+ 边缘柔化去白边 + 紧致裁切留白 + 缩放至 ART_SPEC 标准尺寸
3. 背景与图鉴卡 -> 直接高质量缩放至标准尺寸
4. 合成金色 10 徽章 badge_ten.png（badge_ten_base + num_10）
5. FLAC 音频 -> 裁去首尾静音 + 响度归一化 + 转全平台兼容 MP3（含 8 阶五声音阶连击 sfx_eat_correct_1..8.mp3）
"""
import json
import os
import subprocess
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

RAW_ROOT = os.environ.get("RAW_ASSETS_DIR", "./raw_assets/v1/make10_snake_v1")
SEL_JSON = os.environ.get("SELECTED_JSON", "./raw_assets/v1/selected_assets.json")
GODOT_ASSETS = str(pathlib.Path(__file__).resolve().parent.parent / "make10_snake_godot" / "assets")

NO_MATTING_PREFIXES = ("bg/", "fruits/card_fruit_")


def get_target_size(gkey: str) -> tuple[int, int]:
    if gkey == "bg/bg_menu_hero":
        return (1920, 1080)
    if gkey == "bg/bg_orchard_tile":
        return (512, 512)
    if gkey.startswith("fruits/card_fruit_"):
        return (384, 480)
    if gkey.startswith("fruits/fruit_"):
        return (256, 256)
    if gkey.startswith("numbers/"):
        return (160, 160)
    if gkey == "ui/logo_make10_snake":
        return (640, 320)
    if gkey == "ui/tenframe_basket":
        return (520, 224)
    if gkey == "ui/joystick_base":
        return (256, 256)
    if gkey == "ui/joystick_knob":
        return (140, 140)
    if gkey.startswith("ui/"):
        return (128, 128)
    if gkey.startswith("vfx/"):
        return (192, 192)
    if gkey.endswith("skin_card_preview"):
        return (448, 336)
    if gkey.endswith("body_segment") or gkey.endswith("tail_tip") or gkey.endswith("head_number_bubble"):
        return (192, 192)
    if gkey.endswith("badge_ten_base"):
        return (128, 128)
    return (256, 256)


def flood_fill_remove_white_bg(im: Image.Image, thresh: int = 236) -> Image.Image:
    """从图像四边开始漫水填充移除外部纯白背景，100% 保留内部白色高光与奶油白文字。"""
    rgba = im.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.uint8).copy()
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0].astype(np.int16), arr[:, :, 1].astype(np.int16), arr[:, :, 2].astype(np.int16)

    # 判定“接近纯白且低饱和”的候选背景像素
    is_white = (r >= thresh) & (g >= thresh) & (b >= thresh) & ((np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)) <= 22)

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_white[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_white[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_white[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_white[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_white[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0, 255).astype(np.uint8)
    # 轻微羽化去白边（1px 平滑）
    alpha_im = Image.fromarray(alpha).filter(ImageFilter.GaussianBlur(radius=0.7))
    alpha_arr = np.asarray(alpha_im, dtype=np.uint8).copy()
    alpha_arr[visited & (alpha_arr < 90)] = 0
    arr[:, :, 3] = alpha_arr
    return Image.fromarray(arr)


def crop_and_fit(im: Image.Image, target_size: tuple[int, int], pad_ratio: float = 0.08) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    tw, th = target_size
    max_w = max(1, int(tw * (1.0 - pad_ratio * 2)))
    max_h = max(1, int(th * (1.0 - pad_ratio * 2)))
    im.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ox = (tw - im.width) // 2
    oy = (th - im.height) // 2
    canvas.paste(im, (ox, oy), im)
    return canvas


def process_image(gkey: str, src_path: str, dst_path: str) -> None:
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    im = Image.open(src_path)
    tsize = get_target_size(gkey)
    if any(gkey.startswith(p) for p in NO_MATTING_PREFIXES):
        out = im.convert("RGB").resize(tsize, Image.Resampling.LANCZOS)
        out.save(dst_path, optimize=True)
    else:
        matted = flood_fill_remove_white_bg(im)
        out = crop_and_fit(matted, tsize)
        out.save(dst_path, optimize=True)


def convert_audio_mp3(src_path: str, dst_path: str, is_bgm: bool, semitone_shift: float = 0.0) -> None:
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    filters = []
    if not is_bgm:
        # 裁去开头微弱静音
        filters.append("silenceremove=start_periods=1:start_threshold=-45dB:detection=peak")
    if abs(semitone_shift) > 0.01:
        ratio = 2.0 ** (semitone_shift / 12.0)
        filters.append(f"asetrate=44100*{ratio:.6f},aresample=44100")
    filters.append("loudnorm=I=-16:TP=-1.0:LRA=11" if is_bgm else "dynaudnorm=p=0.9:m=10")
    af = ",".join(filters)
    cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", src_path, "-af", af, "-ar", "44100", "-b:a", "128k", dst_path]
    subprocess.run(cmd, check=True)


def main() -> None:
    sel = json.load(open(SEL_JSON, encoding="utf-8"))
    img_ok = 0
    aud_ok = 0

    for gkey, rel in sorted(sel.items()):
        src = os.path.join(RAW_ROOT, rel.replace("/", os.sep))
        if not os.path.exists(src):
            print(f"[MISS] {src}")
            continue
        if gkey.startswith("audio/"):
            is_bgm = gkey.startswith("audio/bgm/")
            if gkey == "audio/sfx/sfx_eat_correct":
                # 生成 8 阶五声音阶上升连击音效 sfx_eat_correct_1..8.mp3
                semitones = [0.0, 2.0, 4.0, 7.0, 9.0, 12.0, 14.0, 16.0]
                for idx, st in enumerate(semitones, start=1):
                    dst = os.path.join(GODOT_ASSETS, "audio", "sfx", f"sfx_eat_correct_{idx}.mp3")
                    convert_audio_mp3(src, dst, False, st)
                    aud_ok += 1
            elif gkey in ("audio/sfx/sfx_eat_too_big", "audio/sfx/sfx_eat_too_small"):
                base = os.path.basename(gkey)
                convert_audio_mp3(src, os.path.join(GODOT_ASSETS, "audio", "sfx", f"{base}_1.mp3"), False, 0.0)
                convert_audio_mp3(src, os.path.join(GODOT_ASSETS, "audio", "sfx", f"{base}_2.mp3"), False, 1.5)
                aud_ok += 2
            else:
                dst = os.path.join(GODOT_ASSETS, gkey.replace("/", os.sep) + ".mp3")
                convert_audio_mp3(src, dst, is_bgm, 0.0)
                aud_ok += 1
        else:
            dst = os.path.join(GODOT_ASSETS, gkey.replace("/", os.sep) + ".png")
            process_image(gkey, src, dst)
            img_ok += 1

    # 合成金色 badge_ten.png（底托 + 金色 10）并共享给所有皮肤
    base_p = os.path.join(GODOT_ASSETS, "skins", "candy_snake", "badge_ten_base.png")
    ten_p = os.path.join(GODOT_ASSETS, "numbers", "num_10.png")
    if os.path.exists(base_p) and os.path.exists(ten_p):
        b_im = Image.open(base_p).convert("RGBA").resize((128, 128), Image.Resampling.LANCZOS)
        t_im = Image.open(ten_p).convert("RGBA")
        t_im.thumbnail((92, 92), Image.Resampling.LANCZOS)
        b_im.paste(t_im, ((128 - t_im.width) // 2, (128 - t_im.height) // 2), t_im)
        b_im.save(os.path.join(GODOT_ASSETS, "skins", "candy_snake", "badge_ten.png"), optimize=True)

    print(f"INGEST COMPLETE: {img_ok} PNG images + {aud_ok} MP3 audio tracks written to {GODOT_ASSETS}")


if __name__ == "__main__":
    main()
