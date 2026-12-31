# 🤝 Contributing to {{APP_NAME}}

Thanks for wanting to help! Short and sweet rules so everything stays clean.

## Reporting bugs

Open an issue using the **Bug report** template. Include device model, Android version, app version and clear steps to reproduce. **Never paste tokens, passwords, logs with personal data or screenshots with notifications/personal info.**

## Suggesting features

Open a **Feature request** issue describing the problem first, then the idea. Small, focused ideas get merged faster.

## Pull requests

1. Fork the repo and create a branch from `main`: `feat/short-name` or `fix/short-name`.
2. Keep changes small and focused; one feature or fix per PR.
3. Follow the existing code style and the Material 3 design language.
4. Add or update tests when behavior changes.
5. Make sure CI is green (`secret-scan` and `build` jobs).
6. Fill the pull request template.

## Commit style

Use short imperative messages with a type prefix:

```text
feat: add offline cache for history
fix: avoid crash on empty list
docs: clarify permission rationale
```

## Hard rules

- **No secrets, keystores, `.env` files, tokens or personal data** in commits, issues or screenshots.
- **No binaries or generated build output** committed (`build/`, `.dart_tool/`, `*.apk`, `*.aab`, `*.jks`).
- Assets (fonts, icons, sounds, sprites) must have a compatible license and be credited in `README.md`.
- **English (en-US) only** in docs, code, comments, commit messages, issues/PRs and user-facing app/game strings.

## Local checks

CI runs the heavy checks. Locally you can run `flutter analyze` and `flutter test` if you have Flutter installed.

By contributing you agree that your contribution is licensed under the project's license ([MIT](LICENSE)).
