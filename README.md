# Sprite Forge

Pixel-perfect sprite and pixel art studio with layers, frames and a full-hex color picker.

![Platform](https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-blue)
![CI](https://github.com/antigen-vsa/sprite-forge/actions/workflows/ci.yml/badge.svg)
![Release](https://img.shields.io/github/v/release/antigen-vsa/sprite-forge?color=orange)

<!-- badges:start -->
![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
<!-- badges:end -->

## 📖 About

A modern AMOLED pixel art editor for Android: layered PNG canvases, animation frames, spritesheet export, a complete hex color picker, project organizer, gallery saving and native sharing. Built offline-first with Flutter.

**Why it exists:** Gives you pixel-perfect 2D art creation on an AMOLED screen — no internet needed, all your layers and frames saved locally.

## ✨ What it does

- Layered PNG canvases with brush, bucket, line, rect & ellipse tools  
- Real-time animated circular effects (orb/aura) in the hero header and empty state  
- Export individual frames as PNG and a horizontal **spritesheet** JSON + PNG  
- Full-hex color picker (SV square, hue wheel, alpha, RGB sliders, tints/shades, harmony chips, presets)  
- Project library organizer: create, rename, duplicate, delete, tag/category, favorite, search/filter by tags  
- Save projects directly to the app’s Pictures folder / share via Android share sheet (`share_plus`)  
- Gallery save to MediaStore (Android ≥10), no extra permissions  

## 🧰 Features

| Feature | Status | Notes |
| --- | --- | --- |
| Layered PNG canvases with tools | ✅ | Pencil, eraser, bucket, line, rect, ellipse, eyedropper, pan, mirror X |
| Animated circular effects (orb aura) | ✅ | `OrbitalAura` painter, one controller, repaint boundary |
| Export frames → PNG & spritesheet | ✅ | `Exporter.exportFrame`, `buildSpritesheet` |
| Hex color picker (full set) | ✅ | SV square, hue wheel, alpha, RGB, tints, shades, harmonies, presets |
| Project library organizer | ✅ | Create, rename, duplicate, delete, category/tag, favorite, search, filter |
| Save to gallery & share | ✅ | Native `saveToGallery` channel + `share_plus` |
| Offline-first, MIT license | ✅ | All data stays local |

## 🔐 Permissions

Sprite Forge asks only what each feature needs. Nothing is collected unless you turn it on.
| Permission | Required | Why it is needed |
| --- | --- | --- |
| None (uses system storage) | No | Saves images to the app's Pictures directory; works on Android 10+. |

Full list and justification: [`docs/PERMISSIONS.md`](docs/PERMISSIONS.md).

## 📸 Screenshots

| Screen | Artifact |
| --- | --- |
| Home | `docs/assets/screenshot-home.png` *(placeholder – generated at CI emulator-smoke)* |
| Main | `docs/assets/screenshot-main.png` |
| Settings | `docs/assets/screenshot-settings.png` |

## 🏗️ Tech stack

- **Language:** Dart + Flutter  
- **UI:** Material 3 (`material_ui`), Cupertino icons  
- **Engine / libraries:** Flutter 3.50.4, `image`, `path_provider`, `share_plus`, `material_ui`  
- **Minimum Android:** API 24 (Android 10+)  
- **Build:** GitHub Actions (remote, public repo) → release APK artifact  

## 📦 Download

Grab the latest APK from the [Releases](https://github.com/antigen-vsa/sprite-forge/releases) page.
Every release is signed and built from a tagged commit by CI.

## 🛠️ Building

Builds run on GitHub Actions, not on a developer machine:

```bash
gh workflow run ci.yml
gh run watch
gh run download --name app-release-apk   # Android APK
gh run download --name app-web-preview   # Flutter web preview (static build)
```

For the full explanation (and local build notes), see [`docs/BUILD.md`](docs/BUILD.md).
Performance budget, stack matrix and measurement protocol: [`docs/PERFORMANCE.md`](docs/PERFORMANCE.md).

## 🗺️ Roadmap

- [ ] Add detailed performance benchmark results (60 fps target, p95 frame time, frozen frames)  
- [ ] Polish UI animations (orb rotation speed, pulse intensity)  
- [ ] Implement undo/redo history for canvas strokes  
- [ ] Add more built-in palettes (e.g., "Sunset", "Arcade")  
- [ ] Local fallback for devices without Android 10+ (store files manually)  

## 🤝 Contributing

Issues and pull requests are welcome. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first.

## 🔒 Security

Found a vulnerability? **Do not open a public issue.** See [`SECURITY.md`](SECURITY.md).

## 🙏 Credits

- Antigen (partner) — codemodding & review  
- OpenCode team — scaffolding, CI, memory hooks  

## 📄 License

[MIT](LICENSE) © antigen-vsa
