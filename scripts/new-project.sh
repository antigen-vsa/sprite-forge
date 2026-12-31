#!/usr/bin/env bash
# Create a new project repo from antigen-vsa/repo-template, already filled with
# the project name, owner, tagline and description.
#
# Usage:
#   scripts/new-project.sh <repo-name> [--title "Display Name"] [--tagline "..."]
#                          [--desc "What it is"] [--type flutter|kotlin|godot]
#                          [--url "https://..."] [--owner USER] [--dir PATH] [--no-harden]
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: new-project.sh <repo-name> [options]

  --title "Name"        Display name (default: Title Case of repo name)
  --tagline "..."       One-line pitch for the README
  --desc "..."          Repository description / About paragraph
  --type TYPE           flutter (default) | godot | kotlin (kotlin ONLY to wrap an existing web app)
  --url "https://..."   Site URL for the kotlin WebView starter (default: https://example.com)
  --owner USER          GitHub owner (default: current gh user)
  --dir PATH            Local clone directory (default: ./<repo-name>)
  --no-harden           Skip harden-repo.sh
EOF
}

TEMPLATE_REPO="repo-template"
OWNER=""
NAME=""
TITLE=""
TAGLINE=""
DESC=""
TYPE=""
DIR=""
SITE_URL="https://example.com"
HARDEN=1

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0;;
    --title) TITLE="${2:?missing value}"; shift 2;;
    --tagline) TAGLINE="${2:?missing value}"; shift 2;;
    --desc) DESC="${2:?missing value}"; shift 2;;
    --type) TYPE="${2:?missing value}"; shift 2;;
    --url) SITE_URL="${2:?missing value}"; shift 2;;
    --owner) OWNER="${2:?missing value}"; shift 2;;
    --dir) DIR="${2:?missing value}"; shift 2;;
    --no-harden) HARDEN=0; shift;;
    --*) echo "Unknown option: $1" >&2; usage; exit 1;;
    *) NAME="$1"; shift;;
  esac
done

[ -n "$NAME" ] || { usage; exit 1; }
printf '%s' "$NAME" | grep -Eq '^[a-z0-9][a-z0-9-]*$' || { echo "Invalid repo name (use lowercase letters, digits, dashes): $NAME" >&2; exit 1; }
case "$TYPE" in ""|flutter|kotlin|godot) ;; *) echo "--type must be flutter, godot or kotlin (kotlin only for wrapping an existing web app)" >&2; exit 1;; esac
[ -n "$TYPE" ] || TYPE="flutter"
case "$SITE_URL" in http://*|https://*) ;; *) echo "--url must start with http:// or https://" >&2; exit 1;; esac

command -v gh >/dev/null || { echo "gh CLI is required" >&2; exit 1; }
command -v git >/dev/null || { echo "git is required" >&2; exit 1; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }

[ -n "$OWNER" ] || OWNER=$(gh api user --jq .login)
[ -n "$DIR" ] || DIR="./$NAME"
[ -e "$DIR" ] && { echo "Directory already exists: $DIR" >&2; exit 1; }
[ -n "$TITLE" ] || TITLE=$(printf '%s' "$NAME" | tr '-' ' ' | awk '{for (i=1; i<=NF; i++) $i=toupper(substr($i,1,1)) substr($i,2)} 1')
[ -n "$TAGLINE" ] || TAGLINE="TODO: one-line tagline"
[ -n "$DESC" ] || DESC="TODO: describe what $TITLE is and who it is for"
TODAY=$(date +%F)

echo "==> Creating $OWNER/$NAME from $OWNER/$TEMPLATE_REPO"
gh repo create "$OWNER/$NAME" --public --template "$OWNER/$TEMPLATE_REPO" >/dev/null
git clone -q "https://github.com/$OWNER/$NAME.git" "$DIR"
cd "$DIR"

# GitHub may take a few seconds to populate a new repo created from a template.
tries=0
while [ ! -f README.md ] && [ "$tries" -lt 60 ]; do
  tries=$((tries + 1))
  sleep 2
  git fetch -q origin 2>/dev/null || true
  git reset -q --hard origin/main 2>/dev/null || true
done
[ -f README.md ] || { echo "Template files never appeared in $OWNER/$NAME (empty repo)." >&2; exit 1; }

DART_PKG=$(printf '%s' "$NAME" | tr '-' '_')
case "$DART_PKG" in [0-9]*) DART_PKG="app_$DART_PKG";; esac
OWNER_SLUG=$(printf '%s' "$OWNER" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')
ANDROID_PKG="io.github.${OWNER_SLUG}.${DART_PKG}"

if printf '%s\n%s\n%s\n' "$TITLE" "$TAGLINE" "$DESC" | LC_ALL=C grep -q '[^ -~]'; then
  echo "warn: non-ASCII in title/tagline/desc; repos, docs and app strings must be EN-US" >&2
fi

echo "==> Installing $TYPE starter and filling placeholders"
OWNER="$OWNER" REPO="$NAME" APP_NAME="$TITLE" TAGLINE="$TAGLINE" DESC="$DESC" TODAY="$TODAY" TYPE="$TYPE" DART_PKG="$DART_PKG" ANDROID_PKG="$ANDROID_PKG" SITE_URL="$SITE_URL" python3 - <<'PY'
import os, pathlib, re, shutil

root = pathlib.Path(".")
kind = os.environ["TYPE"]
dart_pkg = os.environ["DART_PKG"]
android_pkg = os.environ["ANDROID_PKG"]

# 1) Install the stack starter (keep the template repo's README and .gitignore).
tpl = root / "templates"
if kind == "flutter" and (tpl / "flutter-scaffold" / "app").is_dir():
    src = tpl / "flutter-scaffold" / "app"
    keep_readme = (root / "README.md").read_bytes()
    keep_gitignore = (root / ".gitignore").read_bytes()
    shutil.copytree(src, root, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".idea"))
    (root / "README.md").write_bytes(keep_readme)
    (root / ".gitignore").write_bytes(keep_gitignore)
    old_kt = root / "android/app/src/main/kotlin/com/example/app/MainActivity.kt"
    new_kt = root / "android/app/src/main/kotlin" / pathlib.Path(*android_pkg.split(".")) / "MainActivity.kt"
    new_kt.parent.mkdir(parents=True, exist_ok=True)
    new_kt.write_text(
        old_kt.read_text(encoding="utf-8").replace("package com.example.app", f"package {android_pkg}"),
        encoding="utf-8",
    )
    old_kt.unlink()
    for d in [old_kt.parent, old_kt.parent.parent, old_kt.parent.parent.parent]:
        try:
            d.rmdir()
        except OSError:
            pass
    for p in root.rglob("*"):
        if not p.is_file() or ".git" in p.parts:
            continue
        try:
            s = p.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        o = s
        s = s.replace("com.example.app", android_pkg)
        s = s.replace("package:app/", f"package:{dart_pkg}/")
        if p == root / "pubspec.yaml":
            s = re.sub(r"^name: app$", f"name: {dart_pkg}", s, count=1, flags=re.M)
        if s != o:
            p.write_text(s, encoding="utf-8")
elif kind == "godot" and (tpl / "godot-scaffold").is_dir():
    shutil.copytree(tpl / "godot-scaffold", root, dirs_exist_ok=True)
    preset = root / "export_presets.cfg"
    if preset.exists():
        s = preset.read_text(encoding="utf-8")
        preset.write_text(
            s.replace('package/unique_name="com.example.app"', f'package/unique_name="{android_pkg}"'),
            encoding="utf-8",
        )
elif kind == "kotlin" and (tpl / "kotlin-scaffold").is_dir():
    keep_readme = (root / "README.md").read_bytes()
    keep_gitignore = (root / ".gitignore").read_bytes()
    shutil.copytree(tpl / "kotlin-scaffold", root, dirs_exist_ok=True)
    (root / "README.md").write_bytes(keep_readme)
    (root / ".gitignore").write_bytes(keep_gitignore)
    old_kt = root / "app/src/main/kotlin/com/example/app/MainActivity.kt"
    new_kt = root / "app/src/main/kotlin" / pathlib.Path(*android_pkg.split(".")) / "MainActivity.kt"
    new_kt.parent.mkdir(parents=True, exist_ok=True)
    new_kt.write_text(
        old_kt.read_text(encoding="utf-8").replace("package com.example.app", f"package {android_pkg}"),
        encoding="utf-8",
    )
    old_kt.unlink()
    for d in [old_kt.parent, old_kt.parent.parent, old_kt.parent.parent.parent, old_kt.parent.parent.parent.parent]:
        try:
            d.rmdir()
        except OSError:
            pass
    for p in root.rglob("*"):
        if not p.is_file() or ".git" in p.parts:
            continue
        try:
            s = p.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        if "com.example.app" in s:
            p.write_text(s.replace("com.example.app", android_pkg), encoding="utf-8")
shutil.rmtree(tpl, ignore_errors=True)

# 2) Fill project-level placeholders across every text file.
m = {
    "OWNER": os.environ["OWNER"],
    "REPO": os.environ["REPO"],
    "APP_NAME": os.environ["APP_NAME"],
    "ONE_LINE_TAGLINE": os.environ["TAGLINE"],
    "DESCRIPTION": os.environ["DESC"],
    "DATE": os.environ["TODAY"],
    "SITE_URL": os.environ["SITE_URL"],
}
stack_badges = {
    "flutter": "![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)",
    "kotlin": "![Kotlin](https://img.shields.io/badge/Kotlin-7F52FF?logo=kotlin&logoColor=white)",
    "godot": "![Godot](https://img.shields.io/badge/Godot-478CBF?logo=godotengine&logoColor=white)",
}

changed = 0
for p in sorted(root.rglob("*")):
    if not p.is_file() or ".git" in p.parts:
        continue
    try:
        s = p.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        continue
    o = s
    for k, v in m.items():
        s = s.replace("{{" + k + "}}", v)
    if p.name == "README.md" and kind in stack_badges:
        s = re.sub(
            r"<!-- badges:start -->.*?<!-- badges:end -->",
            "<!-- badges:start -->\n" + stack_badges[kind] + "\n<!-- badges:end -->",
            s,
            count=1,
            flags=re.S,
        )
    if s != o:
        p.write_text(s, encoding="utf-8")
        changed += 1
print(f"  updated {changed} files")
PY

rm -f docs/TEMPLATE-USAGE.md scripts/new-project.sh
rmdir scripts 2>/dev/null || true

git add -A
git commit -q -m "chore: scaffold project from $TEMPLATE_REPO"
git push -q

echo "==> Setting description and topics"
gh repo edit "$OWNER/$NAME" --description "$DESC" >/dev/null
TOPICS="android"
case "$TYPE" in
  flutter) TOPICS="$TOPICS,flutter";;
  kotlin) TOPICS="$TOPICS,kotlin";;
  godot) TOPICS="$TOPICS,godot,game";;
esac
gh repo edit "$OWNER/$NAME" --add-topic "$TOPICS" >/dev/null 2>&1 || true

HARDEN_SCRIPT="${HARDEN_SCRIPT:-$HOME/.config/opencode/scripts/harden-repo.sh}"
if [ "$HARDEN" = 1 ]; then
  if [ -x "$HARDEN_SCRIPT" ]; then
    echo "==> Hardening repository"
    "$HARDEN_SCRIPT" "$OWNER/$NAME" || echo "warn: harden-repo.sh failed, run it manually later" >&2
  else
    echo "==> Hardening skipped (harden-repo.sh not found; set HARDEN_SCRIPT or use --no-harden)"
  fi
fi

LEFT=$(grep -rn "{{" --exclude-dir=.git . | grep -v '\${{' | wc -l | tr -d ' ')
echo
echo "Done: https://github.com/$OWNER/$NAME"
echo "Local clone: $(pwd)"
echo "Remaining placeholders: $LEFT"
if [ "$LEFT" != "0" ]; then
  echo "  Fill the remaining {{...}} (features, permissions, architecture) and push."
fi
