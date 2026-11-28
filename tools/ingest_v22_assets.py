import os
#!/usr/bin/env python3
"""
将用户挑选后的 v2.2 资产（6 套新皮肤 + 5 套新背景 + 选定咬尾巴音效）自动化处理并入库到 Godot 工程：
  - 6 套新皮肤 PNG：边界 Flood-Fill 白底抠图 + 柔和抗锯齿边缘 + 缩放到标准游戏尺寸
  - 5 套新背景 PNG：缩放到 1024x1024 无缝平铺贴图
  - 选定咬尾巴音效：ffmpeg 去静音尾部 + 响度归一化 + 转 128k MP3 覆盖 sfx_self_bonk.mp3
"""
import collections
import json
import pathlib
import subprocess
import sys
from PIL import Image

BATCH_DIR = pathlib.Path(os.environ.get("RAW_OUT_V2_DIR", "./raw_assets/v2"))
GODOT_ASSETS = pathlib.Path(__file__).resolve().parent.parent / "make10_snake_godot" / "assets"


def remove_white_bg(img: Image.Image, thresh: int = 238, soft: int = 26) -> Image.Image:
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    visited = [[False] * w for _ in range(h)]
    q = collections.deque()

    def is_bg(r: int, g: int, b: int) -> bool:
        return r >= thresh - soft and g >= thresh - soft and b >= thresh - soft and max(r, g, b) - min(r, g, b) <= 28

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        r, g, b, a = px[cx, cy]
        lum = (r + g + b) // 3
        if lum >= thresh:
            px[cx, cy] = (r, g, b, 0)
        else:
            alpha = int(max(0, min(255, (thresh - lum) * 255 / max(1, soft))))
            px[cx, cy] = (r, g, b, min(a, alpha))
        for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                nr, ng, nb, _ = px[nx, ny]
                if is_bg(nr, ng, nb):
                    visited[ny][nx] = True
                    q.append((nx, ny))
    return rgba


def trim_and_fit(img: Image.Image, target_w: int, target_h: int, pad: int = 12) -> Image.Image:
    bbox = img.getbbox()
    if bbox:
        img = img.crop(bbox)
    inner_w = max(16, target_w - pad * 2)
    inner_h = max(16, target_h - pad * 2)
    img.thumbnail((inner_w, inner_h), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    ox = (target_w - img.width) // 2
    oy = (target_h - img.height) // 2
    canvas.paste(img, (ox, oy), img)
    return canvas


def main() -> None:
    if len(sys.argv) < 2:
        print("Usage: python ingest_v22_assets.py <selected_v22.json>")
        sys.exit(1)
    sel = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))

    # 1. 入库 6 套新皮肤
    skin_count = 0
    for sid, parts in sel.get("skins", {}).items():
        dst_dir = GODOT_ASSETS / "skins" / sid
        dst_dir.mkdir(parents=True, exist_ok=True)
        for part, rel in parts.items():
            src = BATCH_DIR / rel
            if not src.exists():
                print(f"[WARN] Missing skin file: {src}")
                continue
            im = remove_white_bg(Image.open(src))
            if part == "skin_card_preview":
                out = trim_and_fit(im, 420, 315, pad=10)
            else:
                out = trim_and_fit(im, 256, 256, pad=12)
            out.save(dst_dir / f"{part}.png", optimize=True)
            skin_count += 1

    # 2. 入库 5 套新背景
    bg_count = 0
    bg_dir = GODOT_ASSETS / "bg"
    bg_dir.mkdir(parents=True, exist_ok=True)
    for bkey, rel in sel.get("bgs", {}).items():
        src = BATCH_DIR / rel
        if not src.exists():
            print(f"[WARN] Missing bg file: {src}")
            continue
        im = Image.open(src).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        im.save(bg_dir / f"{bkey}.png", optimize=True)
        bg_count += 1

    # 3. 入库选定的小蛇咬尾巴音效
    bonk_rel = sel.get("bonk", "")
    if bonk_rel:
        src_aud = BATCH_DIR / bonk_rel
        dst_aud = GODOT_ASSETS / "audio" / "sfx" / "sfx_self_bonk.mp3"
        if src_aud.exists():
            subprocess.run(
                [
                    "ffmpeg", "-y", "-i", str(src_aud),
                    "-af", "loudnorm=I=-16:TP=-1.5:LRA=11,afade=t=out:st=1.4:d=0.4",
                    "-b:a", "128k", str(dst_aud),
                ],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            print(f"[OK] Updated sfx_self_bonk.mp3 from {bonk_rel}")

    print(f"[DONE] Ingested {skin_count} skin sprites + {bg_count} backgrounds + sfx_self_bonk.mp3")


if __name__ == "__main__":
    main()
