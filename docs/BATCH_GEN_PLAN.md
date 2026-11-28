# 《凑十小蛇》B 阶段云端批量生成设计方案（BATCH GEN PLAN）

> **执行规范**：基于 `comfyui-colab-gen` 技能，采用 **Colab `L4`（24 GB）单次开机集中批处理**。  
> **降本防空转原则**：按模型分 3 个阶段顺序执行（每模型仅加载 1 次，跑完该模型全部冗余批次后调用 `/free` 释放显存再切换），全程 VM 脱管后台运行；全部写回 `gdrive:<your-folder>/make10_snake_batch_v1/` 后**立刻 `colab stop` 关机止损**，再拉回本机做选图、抠图、转 MP3 与入库。

---

## 1. GPU 选型、总产出量与预算预估

| 阶段 | 使用模型 | 产出内容与冗余倍率 | 数量 | L4 预计耗时 |
|---|---|---|---:|---:|
| **冷启动** | ComfyUI + `rclone` 拉取所需模型 | `FLUX.2 [klein] 4B` + `MOSS-Image INT8` + `Stable Audio 3.0` | — | ~4.0 分钟 |
| **Phase 1** | **FLUX.2 [klein] 4B**（4 步极速） | **全部 6 套完整皮肤**（默认×3 + 5套解锁×2 = 123张）+ 9种水果(×3) + 9张图鉴卡(×2) + 场景/UI/特效(×2~3) | **211 张** | ~7.5 分钟 |
| **Phase 2** | **MOSS-Image INT8**（16 步精准文字） | 定制糖果艺术数字 `0~10` + 符号 `+ = ?`(×2) + `凑十小蛇` 中文主标题 Logo(×3) | **31 张** | ~4.5 分钟 |
| **Phase 3** | **Stable Audio 3.0 Medium Base** | 4 首 BGM/结算短旋律(×3) + 12 类核心卡通音效(×3) | **48 条** | ~7.0 分钟 |
| **回传关机** | OAuth2 `rclone` → `gdrive:<your-folder>/` | 全量写回 Drive 并 `rclone ls` 校验后立刻 `colab stop` | 290 文件 | ~0.8 分钟 |
| **合计** | **Colab `L4`（24 GB，`2.33 CU/hr`）** | **242 张候选图 + 48 条无损音频（含全部 6 套皮肤）** | **290 项** | **约 24～27 分钟（≈ 1.0 CU / ¥0.73）** |

---

## 2. 统一画风 Prompt 锚点（风格圣经）

所有 Phase 1 / Phase 2 贴图共享统一的前缀与后缀锚点，确保 152 张图出自同一“商业 Q 弹糖果厚涂 2D 风”画师之手：

* **通用画风前缀 (`STYLE_PREFIX`)**：
  > `Cut the Rope and Candy Crush style, glossy 2D hand-painted casual mobile game art, plump cute gummy candy texture, soft warm colored outline (no harsh pure black lines), top-left 45-degree soft specular highlight, vibrant pastel macaron colors, ultra-clean vector-like polish, centered composition with generous padding`
* **可抠图纯色底后缀 (`ISOLATED_SUFFIX`)**（用于角色、水果、数字、UI 图标、特效）：
  > `isolated single game asset on solid pure flat white background #FFFFFF, no ground shadow, no text, no watermark, crisp clean silhouette`

---

## 3. Phase 1 详细清单（FLUX.2 [klein] 4B，211 张）

### 3.1 全部 6 套小蛇皮肤（123 张）
* **首发默认皮肤 `candy_snake`（糖果小绿蛇，11 项 × 3 冗余 = 33 张）**：6 种表情蛇头（朝右）、头顶数字泡泡、薄荷绿果冻蛇身、蛇尾、金色奖牌底托、全身立绘。
* **其余 5 套解锁皮肤（每套 6 表情蛇头 + 蛇身 + 蛇尾 + 全身立绘 = 9 项 × 2 冗余 = 18 张/套，共 90 张）**：
  1. **`strawberry_snake`（草莓甜心蛇）**：粉红草莓糖果色 + 黄色草莓籽点缀 + 嫩绿小草莓叶头饰。
  2. **`dino_bobo`（恐龙波波）**：圆滚滚翠绿小恐龙，头顶/背部带圆润明黄小背棘，呆萌可爱。
  3. **`rainbow_gummy`（彩虹软糖蛇）**：梦幻马卡龙粉紫渐变糖果头 + 七彩果冻糖身 + 小星星高光。
  4. **`honey_bee`（小蜜蜂嗡嗡）**：明黄暖棕蜜蜂条纹 + 可爱小触角 + 透明 Q 弹小翅膀。
  5. **`star_dragon`（星际小神龙）**：星空蓝紫渐变形小神龙 + 金色圆润小龙角 + 闪亮星云光点。

### 3.2 9 种数字水果局内贴图（9 项 × 3 冗余 = 27 张，`768×768`）
统一居中饱满圆润轮廓、中心明度柔和方便叠放高对比度艺术数字：
* `fruit_1`（饱满红樱桃 + 绿梗）、`fruit_2`（娇嫩红草莓 + 黄籽绿蒂）、`fruit_3`（明亮鲜黄圆润柠檬 + 小绿叶）、`fruit_4`（脆甜青苹果）、`fruit_5`（宝石蓝圆蓝莓）、`fruit_6`（聚拢圆润紫葡萄串）、`fruit_7`（粉嫩水蜜桃）、`fruit_8`（圆滚滚翠绿花纹小西瓜）、`fruit_9`（圆润金黄小菠萝 + 绿冠）

### 3.3 9 张水果图鉴拟人宝宝卡（9 项 × 2 冗余 = 18 张，`768×960`）
* `card_fruit_1` ～ `card_fruit_9`：对应 9 种水果的可爱拟人 Q 版小宝宝（大眼睛、小手小脚、开心挥手），搭配糖果色梦幻背景，用于水果图鉴收集展示。

### 3.4 场景背景、十格阵、摇杆与核心 UI 图标（13 项 × 2~3 冗余 = 31 张）
* `bg_orchard_tile`（`1024×1024`，×3）：无缝平铺浅奶油绿阳光草地，极淡四叶草与小花暗纹，低对比度绝不抢前景
* `bg_menu_hero`（`1280×720`，×3）：童话果园全景插画，晴朗蓝天白云、彩虹拱门、远方果树山坡，画面中央留出呼吸感
* `tenframe_basket`（`1024×448`，×3）：俯视可爱圆润编织木果篮底盘，内部整齐分成 2 行 × 5 列共 10 个圆润凹槽
* `joystick_base`（`768×768`，×2）& `joystick_knob`（`768×768`，×2）：磨砂奶油白圆盘底座 + Q 弹薄荷糖果球摇杆头
* `star_filled`（×2）& `star_empty`（×2）：闪耀立体金星 vs 柔和浅灰凹槽星
* `flower_bud`、`flower_green`、`flower_yellow`、`flower_red`（各 ×2）：弱项掌握度 4 态可爱小花徽章
* `badge_weakness_clear`（×2）：闪亮彩虹丝带攻克小勋章
* `ico_tutorial_hand`（×2）：圆润可爱的白手套卡通引导小手（食指轻点姿势）
* `ico_trophy`（×2）：圆润金色糖果成就奖杯

### 3.5 特效与难度开关图形图标（6 项 × 2 冗余 = 12 张，`768×768`）
* `vfx_burp_bubble`（彩虹透明饱嗝大泡泡）、`vfx_hungry_wave`（暖黄卡通震动咕噜波纹）、`vfx_bonk_star`（卡通碰撞嘭嘭星花）、`vfx_cloud_shield`（软绵绵发光小白云护盾）、`ico_wall_bounce`（Q弹绿色弹簧盾牌）、`ico_wall_deadly`（卡通红白警示荆棘墙）

---

## 4. Phase 2 详细清单（MOSS-Image INT8，31 张）

MOSS-Image 专攻精准字形与中文立体标题渲染（16 步，`cfg=2.5`）：
* **定制糖果艺术数字 `num_0` ～ `num_9` + `num_10`（金色特别版）**（11 项 × 2 冗余 = 22 张，`768×768`）：
  * 粗圆润糖果立体数字，奶油白高光填充 + 深暖巧克力色厚描边，纯白底居中，确保叠在浅色水果上依然 0.2 秒清晰可辨。
* **糖果算式符号 `sym_plus`（`+`）、`sym_equal`（`=`）、`sym_question`（`?`）**（3 项 × 2 冗余 = 6 张，`768×768`）。
* **游戏中文主标题 Logo `logo_make10_snake`**（×3 冗余 = 3 张，`1024×512`）：
  * 精准渲染中文立体糖果大字 **`凑十小蛇`**，薄荷绿+柠檬黄+草莓粉渐变糖霜质感，点缀迷你小蛇与水果元素，纯白底便于抠图放主菜单！

---

## 5. Phase 3 详细清单（Stable Audio 3.0 Medium Base，48 条）

全部严格遵循 `comfyui-colab-gen` 规范：末尾附带 `Length: <整数> seconds` 防静音，输出 44.1 kHz 无损 FLAC，回本地后统一挑选并转为全平台兼容 `.mp3`（128kbps，峰值归一化 `-1.0 dBFS`）：

### 5.1 背景音乐与结算短旋律（4 首 × 3 冗余 = 12 条）
| 文件前缀 | 时长 | 提示词要点 |
|---|---:|---|
| `bgm_menu` | 30s | Cheerful sunny fairy-tale orchard game menu music, ukulele, marimba, warm soft flute, bouncy acoustic bass, 108 BPM, C major, seamless loop feel |
| `bgm_gameplay` | 45s | Playful upbeat kids puzzle game background music, bright wooden xylophone, pizzicato strings, light shaker percussion, warm piano, 118 BPM, F major |
| `bgm_victory_jingle` | 4s | Joyful celebratory cartoon game level clear fanfare jingle, bright marimba and bells arpeggio with happy orchestral hit, C major |
| `bgm_retry_jingle` | 3s | Cute playful cartoon try-again jingle, gentle comical descending woodwind and pizzicato notes, warm and encouraging |

### 5.2 核心玩法与 UI 音效（12 类 × 3 冗余 = 36 条）
| 文件前缀 | 时长 | 提示词要点 |
|---|---:|---|
| `sfx_eat_correct` | 2s | Crisp juicy cartoon fruit bite crunch followed by sparkling bright marimba wind-chime ascending ding, cute mobile game positive sound |
| `sfx_eat_too_big` | 2s | Cute funny cartoon comical burp hiccup with bouncy inflated balloon bloop, lighthearted kids game sound effect |
| `sfx_eat_too_small` | 2s | Cute playful cartoon hungry stomach grumble gurgle bubble sound, soft comical kids game sound effect |
| `sfx_bean_overflow` | 2s | Light bouncy candy jelly beans popping and hopping boing boing sound effect |
| `sfx_tail_pop` | 2s | Soft gentle soap bubble pop bloop sound effect, cute casual game |
| `sfx_wall_bounce` | 2s | Bouncy elastic jelly trampoline boing duang sound effect, cute rubbery rebound |
| `sfx_self_bonk` | 2s | Cute soft cartoon bonk squeaky bounce sound effect, playful toy bump |
| `sfx_cloud_escape` | 2s | Soft dreamy magical fluffy cloud whoosh shimmer sound effect |
| `sfx_dizzy` | 2s | Classic cute cartoon dizzy spinning stars twinkling chime trill sound effect |
| `sfx_ui_click` | 1s | Clean glossy wooden candy button pop click UI sound effect |
| `sfx_star_pop` | 2s | Sparkling crystal golden star reward ding chime with bright shimmer |
| `sfx_achievement_unlock` | 3s | Happy magical harp and glockenspiel four-note achievement unlocked fanfare |

---

## 6. 回本机后的“筛选 → 精加工 → 自动入库”闭环
1. Colab 脚本写回 `gdrive:<your-folder>/make10_snake_batch_v1/` 并立刻 `colab stop` 后，本机 `rclone` 拉回 `<LOCAL_RAW_DIR>/make10_snake_batch_v1/`。
2. 用本机 Python 自动生成**分组预览拼图（Contact Sheet）**和**音频试听索引页（本地 HTML 播放器）**，让你快速一眼勾选每项的冠军候选（如 `head_happy_v2`、`fruit_2_v1`、`sfx_eat_too_big_v3`）。
3. 选定后运行一键本机后处理脚本：
   * 图像：纯白底精准抠透明通道（去白边柔化）→ 裁切留白 10% → 缩放到 `ART_SPEC.md` 标准尺寸 → 写入 `make10_snake_godot/assets/`；
   * 音频：无损 FLAC 裁去头尾静音 → 峰值归一化 `-1.0 dBFS` → 转全平台 `.mp3` → 写入 `make10_snake_godot/assets/audio/`；
   * 执行 `Godot 4.7 --import` + 自动化测试，直接打包出**全精品美术+音效版 APK 与 HTML5**！
