# Contributing to Make-10 Snake / 参与贡献

Welcome! Contributions of bug fixes, translations, skins, backgrounds, and educational gameplay ideas are very welcome.

## Development Workflow / 开发流程

1. Fork this repository and create a feature branch (`git checkout -b feat/your-feature`).
2. Keep all GDScript files statically typed (Godot 4.7+ GDScript 2.0 style).
3. If you add new Chinese UI strings, regenerate `make10_snake_godot/assets/fonts/NotoSansSC-Subset.ttf` so no missing glyphs appear on Web/Android.
4. Add or update translations in `make10_snake_godot/scripts/autoload/i18n.gd`.
5. Run the headless test suite before opening a Pull Request:
   ```bash
   godot --headless --path make10_snake_godot --script res://tests/test_runner.gd
   ```
   All tests must report `0 failed`.

## Local Configuration / 本机配置隔离

- Never commit `.env.local`, keystores (`*.keystore` / `*.jks`), `rclone` configs, or personal server addresses.
- Use `config.example.env` as the template for local paths and deployment settings.
