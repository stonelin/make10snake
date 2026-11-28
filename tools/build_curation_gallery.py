#!/usr/bin/env python3
"""
读取 selected_assets.json 与 selection_notes.json，生成支持点击图片高清放大预览（Lightbox）的可视化筛选画廊。
"""
import glob
import html
import json
import os
import re
from collections import defaultdict

ROOT = os.environ.get("RAW_ASSETS_DIR", "./raw_assets/v1/make10_snake_v1")
OUT_DIR = os.environ.get("RAW_OUT_DIR", "./raw_assets/v1")
OUT_HTML = os.path.join(OUT_DIR, "curation_gallery.html")


def group_assets():
    groups = defaultdict(list)
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.*"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        ext = os.path.splitext(rel)[1].lower()
        if ext not in (".png", ".flac", ".wav", ".mp3"):
            continue
        m = re.match(r"^(.+)_(v\d+)_\d+_?(\.\w+)$", rel)
        gkey, ver = (m.group(1), m.group(2)) if m else (os.path.splitext(rel)[0], "v1")
        groups[gkey].append({"ver": ver, "rel": rel, "ext": ext})
    return groups


def build_html():
    groups = group_assets()
    sel_path = os.path.join(OUT_DIR, "selected_assets.json")
    note_path = os.path.join(OUT_DIR, "selection_notes.json")
    selected = json.load(open(sel_path, encoding="utf-8")) if os.path.exists(sel_path) else {}
    notes = json.load(open(note_path, encoding="utf-8")) if os.path.exists(note_path) else {}

    img_groups = {k: v for k, v in groups.items() if v[0]["ext"] == ".png"}
    aud_groups = {k: v for k, v in groups.items() if v[0]["ext"] != ".png"}

    sections = []
    sections.append(f"<h2>🖼️ 图像候选筛选（共 {len(img_groups)} 组 / {sum(len(v) for v in img_groups.values())} 张 · 点击图片可高清放大对比）</h2>")
    for gkey, items in sorted(img_groups.items()):
        pick = selected.get(gkey, sorted(items, key=lambda x: x["ver"])[0]["rel"])
        note = notes.get(gkey, "")
        cards = []
        for it in sorted(items, key=lambda x: x["ver"]):
            is_pick = (it["rel"] == pick)
            checked = "checked" if is_pick else ""
            badge = '<span class="badge">★ 推荐</span>' if is_pick else ""
            src = "make10_snake_v1/" + it["rel"]
            cards.append(
                f'<div class="card" data-group="{html.escape(gkey)}" data-rel="{html.escape(it["rel"])}" data-ver="{html.escape(it["ver"])}">'
                f'<img src="{html.escape(src)}" loading="lazy" onclick="openLightbox(this)" title="点击放大预览">'
                f'<label class="ver"><input type="radio" name="{html.escape(gkey)}" value="{html.escape(it["rel"])}" {checked}> {html.escape(it["ver"])} {badge}</label>'
                f'</div>'
            )
        sections.append(f'<div class="group"><div class="gtitle">{html.escape(gkey)} <span class="note">{html.escape(note)}</span></div><div class="row">{"".join(cards)}</div></div>')

    sections.append(f"<h2>🎵 音乐与音效试听筛选（共 {len(aud_groups)} 组 / {sum(len(v) for v in aud_groups.values())} 条 · 已默认选中响度均衡最佳项）</h2>")
    for gkey, items in sorted(aud_groups.items()):
        pick = selected.get(gkey, sorted(items, key=lambda x: x["ver"])[0]["rel"])
        note = notes.get(gkey, "")
        cards = []
        for it in sorted(items, key=lambda x: x["ver"]):
            is_pick = (it["rel"] == pick)
            checked = "checked" if is_pick else ""
            badge = '<span class="badge">★ 推荐</span>' if is_pick else ""
            src = "make10_snake_v1/" + it["rel"]
            cards.append(
                f'<label class="acard"><input type="radio" name="{html.escape(gkey)}" value="{html.escape(it["rel"])}" {checked}>'
                f'<span>{html.escape(it["ver"])} {badge}</span><audio controls preload="none" src="{html.escape(src)}"></audio></label>'
            )
        sections.append(f'<div class="group"><div class="gtitle">{html.escape(gkey)} <span class="note">{html.escape(note)}</span></div><div class="arow">{"".join(cards)}</div></div>')

    doc = f"""<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8"><title>凑十小蛇 · 290 项精品素材筛选画廊（支持放大预览）</title>
<style>
body {{ font-family: "Microsoft YaHei", sans-serif; background: #f0f9ff; color: #0f172a; margin: 0; padding: 20px 28px 90px; }}
h1 {{ color: #16a34a; margin: 0 0 8px; }}
h2 {{ margin-top: 28px; color: #0369a1; border-bottom: 2px solid #bae6fd; padding-bottom: 6px; }}
.group {{ background: #fff; border-radius: 14px; padding: 12px 16px; margin: 12px 0; box-shadow: 0 2px 8px rgba(0,0,0,0.06); }}
.gtitle {{ font-weight: 800; font-size: 15px; margin-bottom: 10px; color: #334155; display: flex; justify-content: space-between; align-items: center; }}
.note {{ font-weight: 400; font-size: 12px; color: #64748b; }}
.row {{ display: flex; flex-wrap: wrap; gap: 14px; }}
.card {{ border: 3px solid #e2e8f0; border-radius: 12px; padding: 8px; text-align: center; background: #f8fafc; transition: border-color 0.15s; }}
.card:has(input:checked) {{ border-color: #22c55e; background: #f0fdf4; }}
.card img {{ width: 200px; height: 200px; object-fit: contain; display: block; cursor: zoom-in; background: repeating-conic-gradient(#e2e8f0 0% 25%, #fff 0% 50%) 50% / 16px 16px; border-radius: 8px; }}
.card img:hover {{ transform: scale(1.02); }}
.ver {{ display: block; margin-top: 8px; font-weight: 700; font-size: 14px; cursor: pointer; }}
.badge {{ background: #fef08a; color: #854d0e; font-size: 11px; padding: 2px 6px; border-radius: 999px; margin-left: 4px; }}
.arow {{ display: flex; flex-wrap: wrap; gap: 12px; }}
.acard {{ display: flex; align-items: center; gap: 8px; border: 2px solid #e2e8f0; border-radius: 10px; padding: 8px 12px; cursor: pointer; background: #f8fafc; }}
.acard:has(input:checked) {{ border-color: #22c55e; background: #f0fdf4; }}
.bar {{ position: fixed; bottom: 0; left: 0; right: 0; background: #0f172a; color: #fff; padding: 12px 24px; display: flex; justify-content: space-between; align-items: center; z-index: 20; }}
button {{ background: #22c55e; color: #fff; border: none; border-radius: 10px; padding: 10px 20px; font-size: 15px; font-weight: 800; cursor: pointer; }}
/* Lightbox 放大预览弹窗 */
#lightbox {{ display: none; position: fixed; inset: 0; background: rgba(15, 23, 42, 0.88); z-index: 100; flex-direction: column; align-items: center; justify-content: center; padding: 24px; }}
#lightbox.open {{ display: flex; }}
#lb-img {{ max-width: 88vw; max-height: 76vh; object-fit: contain; border-radius: 14px; background: repeating-conic-gradient(#cbd5e1 0% 25%, #fff 0% 50%) 50% / 20px 20px; box-shadow: 0 20px 50px rgba(0,0,0,0.5); }}
#lb-caption {{ color: #f8fafc; font-size: 18px; font-weight: 700; margin-top: 14px; }}
.lb-controls {{ display: flex; gap: 12px; margin-top: 14px; }}
.lb-btn {{ background: #334155; color: #fff; padding: 8px 18px; border-radius: 10px; font-size: 14px; }}
.lb-btn.pick {{ background: #22c55e; }}
.lb-close {{ position: fixed; top: 18px; right: 26px; font-size: 30px; background: rgba(255,255,255,0.15); width: 46px; height: 46px; border-radius: 50%; padding: 0; }}
</style></head><body>
<h1>凑十小蛇 · 290 项精品素材筛选与试听画廊</h1>
<p><strong>点击任意图片可高清放大预览</strong>（支持键盘 ← / → 切换同组版本、Esc 关闭，也可在放大页直接选中）。选完点底部按钮导出 <code>selected_assets.json</code>。</p>
{"".join(sections)}
<div class="bar">
  <span>共 {len(img_groups)} 组图像 + {len(aud_groups)} 组音频（均已预选推荐项）</span>
  <button onclick="exportSelection()">💾 导出修改后的 selected_assets.json</button>
</div>

<div id="lightbox" onclick="if(event.target===this) closeLightbox()">
  <button class="lb-close" onclick="closeLightbox()">×</button>
  <img id="lb-img" src="">
  <div id="lb-caption"></div>
  <div class="lb-controls">
    <button class="lb-btn" onclick="stepLightbox(-1)">◀ 同组上一张 (←)</button>
    <button class="lb-btn pick" id="lb-pick-btn" onclick="pickCurrentInLightbox()">✓ 选中此版本</button>
    <button class="lb-btn" onclick="stepLightbox(1)">同组下一张 (→) ▶</button>
  </div>
</div>

<script>
let lbCards = [];
let lbIdx = 0;

function openLightbox(imgEl) {{
  const card = imgEl.closest('.card');
  const row = card.closest('.row');
  lbCards = Array.from(row.querySelectorAll('.card'));
  lbIdx = lbCards.indexOf(card);
  renderLightbox();
  document.getElementById('lightbox').classList.add('open');
}}

function renderLightbox() {{
  const card = lbCards[lbIdx];
  const img = card.querySelector('img');
  const radio = card.querySelector('input[type=radio]');
  document.getElementById('lb-img').src = img.src;
  document.getElementById('lb-caption').textContent = `${{card.dataset.group}}  ·  ${{card.dataset.ver}}  (${{lbIdx + 1}}/${{lbCards.length}})`;
  const btn = document.getElementById('lb-pick-btn');
  btn.textContent = radio.checked ? '✓ 当前已选中' : '选中此版本';
}}

function stepLightbox(delta) {{
  if (!lbCards.length) return;
  lbIdx = (lbIdx + delta + lbCards.length) % lbCards.length;
  renderLightbox();
}}

function pickCurrentInLightbox() {{
  const card = lbCards[lbIdx];
  card.querySelector('input[type=radio]').checked = true;
  renderLightbox();
}}

function closeLightbox() {{
  document.getElementById('lightbox').classList.remove('open');
}}

document.addEventListener('keydown', (e) => {{
  if (!document.getElementById('lightbox').classList.contains('open')) return;
  if (e.key === 'Escape') closeLightbox();
  else if (e.key === 'ArrowLeft') stepLightbox(-1);
  else if (e.key === 'ArrowRight') stepLightbox(1);
}});

function exportSelection() {{
  const res = {{}};
  document.querySelectorAll('input[type=radio]:checked').forEach(el => {{ res[el.name] = el.value; }});
  const blob = new Blob([JSON.stringify(res, null, 2)], {{type: 'application/json'}});
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'selected_assets.json';
  a.click();
}}
</script></body></html>"""
    with open(OUT_HTML, "w", encoding="utf-8") as f:
        f.write(doc)
    print(f"UPDATED GALLERY WITH LIGHTBOX: {OUT_HTML}")


if __name__ == "__main__":
    build_html()
