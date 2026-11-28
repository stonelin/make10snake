# 凑十小蛇 (Make-10 Snake)

[English](README.md) | 简体中文

**《凑十小蛇》** 是一款基于 **Godot 4.7+ (GDScript 2.0)** 开发的跨平台儿童数感益智小游戏，面向小学低年级（6–8 岁）孩子，将 **凑十法、20 以内动态目标加法、0–20 加减混合运算** 融入轻松无挫败感的贪吃蛇果园大冒险。

---

## 核心特色

- **丰富玩法模式**
  - **闯关冒险（12 关）**：循序渐进的速度曲线、运动水果与渐隐十格阵视觉脚手架。
  - **经典无尽**：动态难度递增、饱食度饥饿机制、自动快照续玩，并内置 **10 分钟护眼限时**（到期触发 5 分钟休息倒计时，支持家长两位数乘法验证解锁）。
  - **20 以内动态目标（闯关 + 无尽）**：目标数在 `7`–`20` 之间随机切换，每次目标登场自动短暂暂停并播放大卡片动画提示。
  - **加减混合（闯关 + 无尽）**：目标数在 `0`–`20` 之间随机切换，加法正数果与紫色减法瘦身果均衡混合出题。
  - **弱项智能特训**：基于拉普拉斯平滑统计各数字组合的错题与反应时间，悄悄加强薄弱数字训练。
- **装扮收集与排行榜**
  - **12 套可解锁小蛇皮肤**：全部按通用游戏进度/难度开关成就解锁，不绑死闯关星数，纯玩无尽模式也能解锁全套皮肤。
  - **4 套清爽低干扰场景背景**：阳光果园、海风沙滩、樱花草坪、冰雪童话，随时自由切换。
  - **9 种水果图鉴** 与 **7 模式独立 Top 10 排行榜**。
- **中英文实时切换**
  - 主界面右上角与设置页均支持一键切换 **简体中文 / English**。
- **全平台贴心操控**
  - **PC（Windows / 网页）**：鼠标指哪游哪、WASD / 方向键移动、空格或左键按住冲刺、`F11` / `Alt+Enter` 切换全屏。
  - **手机（Android / 移动网页）**：动态浮现或固定虚拟摇杆 + 右下角冲刺能量按钮。

---

## 目录结构

```text
.
├── make10_snake_godot/          # Godot 4.7+ 游戏工程
│   ├── project.godot
│   ├── export_presets.cfg       # Web / Android / Windows 导出预设
│   ├── scenes/                  # 主场景
│   ├── scripts/
│   │   ├── autoload/            # GameData、SaveManager、I18n、WeaknessTracker、AudioManager、GameManager
│   │   ├── entities/            # 小蛇实体与水果实体
│   │   ├── resources/           # 强类型 Resource 定义
│   │   └── *.gd                 # 游戏主控、HUD、主菜单、摇杆、冲刺按钮、护眼休息锁
│   ├── assets/                  # 精灵贴图、场景背景、音效音乐、开源中文字体子集
│   └── tests/test_runner.gd     # Headless 自动化测试集
├── docs/                        # 游戏策划（GDD）、美术/音频规范与批量生成文档
├── tools/                       # 资产抠图入库、预览页生成等辅助脚本
├── config.example.env           # 本机路径与部署配置模板（复制为 .env.local 使用）
├── CONTRIBUTING.md
└── LICENSE
```

---

## 快速开始

### 环境要求
- **Godot 4.7+**（标准 GDScript 版）
- *（可选）* Python 3.10+（如需使用 `tools/` 下的抠图入库或字体子集脚本，依赖 `Pillow`、`fonttools`）

### 本地运行
1. 使用 Godot 4.7+ 打开 `make10_snake_godot/project.godot`。
2. 按 `F5` 运行。

### 运行自动化单元测试
```bash
godot --headless --path make10_snake_godot --script res://tests/test_runner.gd
```

### 命令行导出三端包
```bash
# HTML5 网页版
godot --headless --path make10_snake_godot --export-release "Web" make10_snake_godot/build/web/index.html

# Windows 桌面版
godot --headless --path make10_snake_godot --export-release "Windows Desktop" make10_snake_godot/build/windows/Make10Snake.exe

# Android 安装包
godot --headless --path make10_snake_godot --export-debug "Android" make10_snake_godot/build/android/Make10Snake.apk
```

### 本机配置与个人服务器隔离
请将 `config.example.env` 复制为 `.env.local`（已被 `.gitignore` 忽略）填写本机 Godot 路径、原始资产目录或远程服务器地址，切勿将个人路径、密钥或服务器信息提交到 Git 仓库。

---

## 开源协议
- 代码与文档采用 [MIT License](LICENSE) 开源。
- 内置字体子集 `NotoSansSC-Subset.ttf` 衍生自 Google **Noto Sans SC**（SIL Open Font License 1.1）。
