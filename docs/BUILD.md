# 🛠️ Building — {{APP_NAME}}

## Remote build (recommended)

The project is set up for **remote-first** development: compilation happens on GitHub Actions, and any device only downloads the result.

```bash
# trigger the workflow manually
gh workflow run ci.yml

# follow the run
gh run watch

# download the release APK artifact (CI already ran unzip -t + apksigner verify)
gh run download --name app-release-apk
```

The phone never validates APKs: integrity (`unzip -t`) and signature (`apksigner verify`) run inside the CI job, and the runner log is the proof. Only download the final APK when you are delivering it.

What CI does:

1. **secret-scan** — runs gitleaks over the whole git history (second safety barrier).
2. **check** — auto-detects the project type (`pubspec.yaml` → Flutter, `settings.gradle(.kts)` → Kotlin/WebView, none → build skipped).
3. **build-flutter** — `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --release`, verifies the signature with `apksigner`, uploads the APK artifact (`app-release-apk`).
4. **build-web** — `flutter pub get`, `flutter build web --release`, uploads the web preview artifact (`app-web-preview`).
5. **perf-flutter** — when `integration_test/perf_test.dart` + `test_driver/perf_driver.dart` exist, boots the Android emulator and runs the profile-mode scroll test with `flutter drive --profile --no-dds`; prints frame timings in the job summary and uploads `perf-report` (informational — real-device numbers are required for acceptance).
6. **build-kotlin** — installs Gradle 9.9.4 (pinned `gradle/actions/setup-gradle`), optionally decodes the four signing secrets into a temporary `key.properties`, runs `gradle assembleRelease --no-daemon` (JDK 17), verifies ZIP integrity and signature with `apksigner`, rejects a debug-signed APK when signing secrets are set, removes the temporary files and uploads the APK artifact (`app-release-apk`). Kotlin is only for wrapping an existing web app; the `kotlin` starter (minimal WebView wrapper) comes from `templates/kotlin-scaffold/`.
7. **build-godot** — when `project.godot` exists: downloads Godot 4.8-stable + export templates (cached), generates a debug keystore (or uses the `ANDROID_KEYSTORE_*` secrets as the release keystore, since Godot needs the same password for store and key), runs `--headless --import` and `--export-release`, verifies the APK with `apksigner`, uploads `app-release-apk`. `package/signed=false` in a preset yields an unsigned APK, so the script forces `package/signed=true` in the runner copy and signs with the debug key fallback when secrets are absent. See `templates/godot-scaffold/` for a minimal project + preset.
8. **emulator-smoke** — checks out the repo, downloads the APK artifact and runs `.github/scripts/emulator-smoke.sh` on the emulator; the script installs the release APK on an Android emulator, launches it, checks it is still alive after 15 s and the crash buffer is clean; uploads screenshot + logs (`emulator-smoke`). A green build without launching the app is not acceptance. See [`PERFORMANCE.md`](PERFORMANCE.md) for the performance budget and measurement protocol.

> APK **size is not a goal**. Fluidity and frame time are. Measure in profile/release mode on a real device — never judge performance from the web preview.

## Web preview (Flutter)

CI publishes a static web build as an artifact so the UI can be previewed without compiling on the phone:

```bash
gh run download --name app-web-preview   # downloads into ./app-web-preview/
python3 -m http.server 8080 -d app-web-preview
# open http://localhost:8080
```

Plugins that only exist on Android may throw on web; the preview is for layout and navigation checks.

## Local build (desktop only — never on the phone)

This project is **remote-first**: the phone only edits text and downloads the final artifact. A desktop developer with Flutter {{FLUTTER_VERSION}} (stable) and the Android SDK may build locally:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Release flow

1. Bump `version` in `pubspec.yaml` (or `build.gradle.kts` for Kotlin apps).
2. Update [`CHANGELOG.md`](../CHANGELOG.md).
3. Tag a commit (`vX.Y.Z`) and push the tag, or create a Release from the Actions run.
4. Attach the signed APK artifact to the Release.

## Signing

Release signing keys never enter the repository. They live in GitHub Actions Secrets and are decoded to a temporary file inside the runner only, then deleted at the end of the job.

### 1. Create the keystore (once, on a trusted machine)

```bash
keytool -genkeypair -v -keystore release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias release
base64 -w0 release.jks > release.jks.base64
```

Keep `release.jks` and its passwords safe and backed up outside this repo. Losing them means you can never update the app under the same signature.

### 2. Add four repository secrets

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | contents of `release.jks.base64` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | key alias (e.g. `release`) |
| `ANDROID_KEY_PASSWORD` | key password (often the same as the keystore password) |

```bash
gh secret set ANDROID_KEYSTORE_BASE64 < release.jks.base64
gh secret set ANDROID_KEYSTORE_PASSWORD
gh secret set ANDROID_KEY_ALIAS
gh secret set ANDROID_KEY_PASSWORD
```

With the four secrets set, `build-flutter` writes a temporary `android/key.properties` (gitignored) and builds a release-signed APK. `build-kotlin` writes a temporary `key.properties` at the repo root the same way. The signature is verified with `apksigner`; if the secrets are set but the APK still comes out debug-signed, the job fails instead of publishing a fake release. Without the secrets, the APK is debug-signed and still installable.

### 3. Make Gradle read `android/key.properties` (Flutter)

The Flutter scaffold shipped with new projects already does this. If the app was created with plain `flutter create`, add this to `android/app/build.gradle.kts`:

```kotlin
import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}
```

For Kotlin/WebView apps, the `kotlin` starter scaffolds `signingConfigs.release` in `app/build.gradle.kts` reading `key.properties` from the repo root (falling back to the debug config), and `build-kotlin` injects `key.properties` from the four secrets just like Flutter.
