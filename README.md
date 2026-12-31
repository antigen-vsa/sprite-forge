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

**Why it exists:** {{THE_PROBLEM_IT_SOLVES}}

## ✨ What it does

- {{FEATURE_1}}
- {{FEATURE_2}}
- {{FEATURE_3}}

## 🧰 Features

| Feature | Status | Notes |
| --- | --- | --- |
| {{FEATURE_A}} | ✅ | {{NOTE_A}} |
| {{FEATURE_B}} | 🚧 | {{NOTE_B}} |
| {{FEATURE_C}} | 📋 | Planned |

## 🔐 Permissions

Sprite Forge asks only for what each feature needs. Nothing is collected unless you turn it on.

| Permission | Required | Why it is needed |
| --- | --- | --- |
| `{{ANDROID_PERMISSION}}` | Yes / No | {{REASON}} |

Full list and justification: [`docs/PERMISSIONS.md`](docs/PERMISSIONS.md).

## 📸 Screenshots

| Home | Main screen | Settings |
| --- | --- | --- |
| ![Home](docs/assets/screenshot-1.png) | ![Main](docs/assets/screenshot-2.png) | ![Settings](docs/assets/screenshot-3.png) |

## 🏗️ Tech stack

- **Language:** {{KOTLIN_OR_DART}}
- **UI:** {{JETPACK_COMPOSE_OR_MATERIAL3}}
- **Engine / libraries:** {{ENGINE_OR_LIBS}}
- **Minimum Android:** {{MIN_SDK}}
- **Build:** GitHub Actions (remote) → release APK artifact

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

For the full explanation (and local build notes), see [`docs/BUILD.md`](docs/BUILD.md). Performance budget, stack matrix and measurement protocol: [`docs/PERFORMANCE.md`](docs/PERFORMANCE.md).

## 🗺️ Roadmap

- [x] {{DONE}}
- [ ] {{NEXT}}
- [ ] {{LATER}}

## 🤝 Contributing

Issues and pull requests are welcome. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first.

## 🔒 Security

Found a vulnerability? **Do not open a public issue.** See [`SECURITY.md`](SECURITY.md).

## 🙏 Credits

- {{CREDIT_OR_REMOVE}}

## 📄 License

[MIT](LICENSE) © antigen-vsa