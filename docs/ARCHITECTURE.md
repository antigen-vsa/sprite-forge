# 🏗️ Architecture — Sprite Forge

## Goals

- **Offline-first:** the app must be useful without internet.
- **Modular:** features live in independent modules that are easy to test and remove.
- **Responsive:** the UI adapts from small phones to tablets in portrait and landscape.
- **Low footprint:** keep dependencies and visual effects minimal; respect battery and RAM.

## Module layout

```text
Sprite Forge/
├── app/                  # entry point, navigation, DI
├── core/                 # design system, theme, shared utilities
├── feature/              # one folder per feature
│   ├── {{feature_1}}/
│   └── {{feature_2}}/
├── data/                 # repositories, storage, migrations
└── test/                 # unit and widget tests
```

## Layers

1. **UI** — widgets/screens only render state and forward user intents.
2. **State** — controllers/blocs hold feature state and call repositories.
3. **Domain** — pure use-cases and models, no platform code.
4. **Data** — storage, network clients, platform channels.

Dependencies point inward: `UI → State → Domain → Data`.

## Data & persistence

- {{STORAGE_CHOICE}} (e.g. SQLite, DataStore, Isar)
- Schema migrations are versioned and tested.
- Sensitive data is encrypted at rest with a device-bound key.

## Remote builds

All compilation, linting and tests run in GitHub Actions. The release APK is produced only by the CI workflow and attached to a GitHub Release.
