#!/usr/bin/env python3
"""
生成 v2.2 资产挑选与音效试听 HTML 页面：
  - 6 种小蛇咬尾巴音效（sfx_self_bonk_opt1..6）可视化试听单选
  - 5 套新场景背景（每套 2 候选）点击放大预览与单选
  - 6 套新小蛇皮肤预览（head_happy / skin_card_preview 2 选 1，其余部件全览）
  - 导出 selected_v22.json 供一键入库
"""
import glob
import json
import os
import pathlib

ROOT = pathlib.Path(os.environ.get("RAW_ASSETS_V2_DIR", "./raw_assets/v2/make10_snake_v2"))
OUT_HTML = pathlib.Path(os.environ.get("RAW_OUT_V2_DIR", "./raw_assets/v2")) / "review_v22.html"

BONK_LABELS = {
    "sfx_self_bonk_opt1": "方案 1 · 软木塞轻咚（温润木质低频）",
    "sfx_self_bonk_opt2": "方案 2 · Q弹果冻碰碰（柔和弹性咚）",
    "sfx_self_bonk_opt3": "方案 3 · 可爱小鼓轻咚（手鼓双轻敲）",
    "sfx_self_bonk_opt4": "方案 4 · 圆润马林巴轻敲（温暖木琴低音）",
    "sfx_self_bonk_opt5": "方案 5 · 毛绒抱枕轻撞（软绵噗咚）",
    "sfx_self_bonk_opt6": "方案 6 · 泡泡糖轻噗咚（低音泡泡+木鱼）",
}

BG_LABELS = {
    "bg_beach_tile": "海风沙滩",
    "bg_starry_tile": "梦幻星空",
    "bg_candy_tile": "糖果乐园",
    "bg_sakura_tile": "樱花草坪",
    "bg_snow_tile": "冰雪童话",
}

SKIN_LABELS = {
    "ocean_whale": "海洋小蓝鲸",
    "bamboo_panda": "森林小熊猫",
    "ice_penguin": "雪糕小企鹅",
    "sunny_lion": "阳光小狮子",
    "cloud_unicorn": "云朵独角兽",
    "pumpkin_elf": "南瓜小精灵",
}


def rel_url(p: pathlib.Path) -> str:
    return p.relative_to(OUT_HTML.parent).as_posix()


def main() -> None:
    bonks = []
    for k, label in BONK_LABELS.items():
        files = sorted(ROOT.glob(f"audio/sfx/{k}_*.*"))
        if files:
            bonks.append({"id": k, "label": label, "src": rel_url(files[0])})

    bgs = []
    for k, label in BG_LABELS.items():
        cands = []
        for v in (1, 2):
            files = sorted(ROOT.glob(f"bg/{k}_v{v}_*.*"))
            if files:
                cands.append({"v": v, "src": rel_url(files[0])})
        bgs.append({"id": k, "label": label, "cands": cands})

    skins = []
    for sid, label in SKIN_LABELS.items():
        parts = []
        for pname in ["skin_card_preview", "head_happy", "head_open", "head_joy", "head_full", "head_hungry", "head_dizzy", "body_segment", "tail_tip"]:
            cands = []
            for v in (1, 2):
                files = sorted(ROOT.glob(f"skins/{sid}/{pname}_v{v}_*.*"))
                if files:
                    cands.append({"v": v, "src": rel_url(files[0])})
            if cands:
                parts.append({"part": pname, "cands": cands})
        skins.append({"id": sid, "label": label, "parts": parts})

    data_json = json.dumps({"bonks": bonks, "bgs": bgs, "skins": skins}, ensure_ascii=False)

    html = f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<title>凑十小蛇 v2.2 资产试听与挑图预览页</title>
<style>
  body {{ font-family: "Microsoft YaHei", sans-serif; background: #f8fafc; color: #0f172a; margin: 0; padding: 24px 28px 90px; }}
  h1 {{ margin: 0 0 8px; color: #0369a1; }}
  h2 {{ margin: 28px 0 12px; padding-bottom: 6px; border-bottom: 2px solid #bae6fd; color: #0f172a; }}
  .tip {{ color: #475569; margin-bottom: 18px; }}
  .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); gap: 16px; }}
  .card {{ background: #fff; border: 3px solid #e2e8f0; border-radius: 16px; padding: 14px; transition: .15s; cursor: pointer; }}
  .card.selected {{ border-color: #16a34a; background: #f0fdf4; box-shadow: 0 0 0 3px rgba(22,163,74,.2); }}
  .card img {{ width: 100%; height: 190px; object-fit: contain; background: #f1f5f9; border-radius: 10px; cursor: zoom-in; }}
  .card audio {{ width: 100%; margin-top: 8px; }}
  .title {{ font-weight: 700; margin-bottom: 8px; }}
  .sub-grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 12px; margin-bottom: 18px; }}
  .bar {{ position: fixed; left: 0; right: 0; bottom: 0; background: #0f172a; color: #fff; padding: 14px 28px; display: flex; align-items: center; justify-content: space-between; z-index: 90; }}
  .btn {{ background: #22c55e; color: #fff; border: none; border-radius: 12px; padding: 12px 24px; font-size: 16px; font-weight: 700; cursor: pointer; }}
  .btn:hover {{ background: #16a34a; }}
  #lightbox {{ display:none; position:fixed; inset:0; background:rgba(15,23,42,.85); z-index:999; align-items:center; justify-content:center; }}
  #lightbox img {{ max-width:92vw; max-height:92vh; border-radius:16px; background:#fff; }}
</style>
</head>
<body>
  <h1>凑十小蛇 v2.2 · 音效试听与新皮肤/背景预览</h1>
  <div class="tip">点击图片可放大预览；点击卡片可选中您最喜欢的版本；选完后点击底部「导出选择结果」或直接告诉我方案编号即可入库！</div>

  <h2>1. 小蛇咬尾巴音效备选（6 选 1）</h2>
  <div id="bonk-grid" class="grid"></div>

  <h2>2. 新增 5 套场景背景（每套 2 选 1）</h2>
  <div id="bg-box"></div>

  <h2>3. 新增 6 套小蛇皮肤（点击可放大检查细节）</h2>
  <div id="skin-box"></div>

  <div class="bar">
    <div id="summary">已默认选中全部第 1 候选</div>
    <button class="btn" onclick="exportSelection()">导出 selected_v22.json</button>
  </div>
  <div id="lightbox" onclick="this.style.display='none'"><img id="lb-img" /></div>

<script>
const DATA = {data_json};
const sel = {{ bonk: DATA.bonks[0]?.src || "", bgs: {{}}, skins: {{}} }};
DATA.bgs.forEach(b => {{ if (b.cands[0]) sel.bgs[b.id] = b.cands[0].src; }});
DATA.skins.forEach(s => {{
  sel.skins[s.id] = {{}};
  s.parts.forEach(p => {{ if (p.cands[0]) sel.skins[s.id][p.part] = p.cands[0].src; }});
}});

function zoom(src, e) {{
  e.stopPropagation();
  document.getElementById('lb-img').src = src;
  document.getElementById('lightbox').style.display = 'flex';
}}

function render() {{
  const bgGrid = document.getElementById('bonk-grid');
  bgGrid.innerHTML = '';
  DATA.bonks.forEach(b => {{
    const div = document.createElement('div');
    div.className = 'card' + (sel.bonk === b.src ? ' selected' : '');
    div.onclick = () => {{ sel.bonk = b.src; render(); }};
    div.innerHTML = `<div class="title">${{b.label}}</div><audio controls src="${{b.src}}" onclick="event.stopPropagation()"></audio>`;
    bgGrid.appendChild(div);
  }});

  const bgBox = document.getElementById('bg-box');
  bgBox.innerHTML = '';
  DATA.bgs.forEach(b => {{
    const h = document.createElement('h3'); h.textContent = b.label; bgBox.appendChild(h);
    const g = document.createElement('div'); g.className = 'grid'; bgBox.appendChild(g);
    b.cands.forEach(c => {{
      const div = document.createElement('div');
      div.className = 'card' + (sel.bgs[b.id] === c.src ? ' selected' : '');
      div.onclick = () => {{ sel.bgs[b.id] = c.src; render(); }};
      div.innerHTML = `<div class="title">${{b.label}} · 候选 v${{c.v}}</div><img src="${{c.src}}" onclick="zoom('${{c.src}}', event)" />`;
      g.appendChild(div);
    }});
  }});

  const skinBox = document.getElementById('skin-box');
  skinBox.innerHTML = '';
  DATA.skins.forEach(s => {{
    const h = document.createElement('h3'); h.textContent = s.label + ' (' + s.id + ')'; skinBox.appendChild(h);
    const g = document.createElement('div'); g.className = 'sub-grid'; skinBox.appendChild(g);
    s.parts.forEach(p => {{
      p.cands.forEach(c => {{
        const div = document.createElement('div');
        div.className = 'card' + (sel.skins[s.id][p.part] === c.src ? ' selected' : '');
        div.onclick = () => {{ sel.skins[s.id][p.part] = c.src; render(); }};
        div.innerHTML = `<div class="title">${{p.part}} v${{c.v}}</div><img src="${{c.src}}" onclick="zoom('${{c.src}}', event)" />`;
        g.appendChild(div);
      }});
    }});
  }});

  const bonkIdx = DATA.bonks.findIndex(x => x.src === sel.bonk) + 1;
  document.getElementById('summary').textContent = `当前咬尾巴音效：方案 ${{bonkIdx}} | 5 套新背景已选 | 6 套新皮肤已选`;
}}

function exportSelection() {{
  const blob = new Blob([JSON.stringify(sel, null, 2)], {{type:'application/json'}});
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'selected_v22.json';
  a.click();
}}
render();
</script>
</body>
</html>"""
    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    OUT_HTML.write_text(html, encoding="utf-8")
    print(f"Generated review page: {OUT_HTML}")


if __name__ == "__main__":
    main()
