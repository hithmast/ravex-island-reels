#!/bin/bash
# Copy new RAVE X images and videos into hithmast/ravex-island-reels and push.
# Skips any filename already in the repo. Does not publish to Instagram.
set -euo pipefail

REPO_DIR="${REPO_DIR:-/tmp/ravex-island-reels}"
REMOTE="hithmast/ravex-island-reels"

if ! command -v gh >/dev/null; then
  echo "gh is not available" >&2
  exit 1
fi

if [ ! -d "$REPO_DIR/.git" ]; then
  gh repo clone "$REMOTE" "$REPO_DIR"
fi

cd "$REPO_DIR"
git pull --ff-only origin main
git config user.email "70377134+hithmast@users.noreply.github.com"
git config user.name "Ali Emara"

mkdir -p brand instagram generated/images generated/videos source site/djs app-screenshots reference

copy_new() {
  local src="$1" dest="$2"
  [ -d "$src" ] || return 0
  find "$src" -type f \( \
    -iname '*.mp4' -o -iname '*.mov' -o -iname '*.webm' -o \
    -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o \
    -iname '*.webp' -o -iname '*.gif' \
  \) -print0 | while IFS= read -r -d '' file; do
    local base
    base="$(basename "$file")"
    case "$base" in
      SnapReels*.mp4) base="original-island-reel.mp4" ;;
    esac
    if git ls-files | awk -F/ '{print $NF}' | grep -Fxq "$base"; then
      continue
    fi
    cp -n "$file" "$dest/$base"
    echo "add $dest/$base"
  done
}

copy_new /workspace/artifacts/instagram instagram
copy_new /workspace/artifacts/imagine_images generated/images
copy_new /workspace/artifacts/rendered generated/images
copy_new /workspace/artifacts/imagine_videos generated/videos
copy_new /workspace/attachments source
copy_new /workspace/screenshots app-screenshots
copy_new /workspace/artifacts/searched_images reference

# Loose generated masters at the artifacts root.
find /workspace/artifacts -maxdepth 1 -type f \( -iname '*.mp4' -o -iname '*.mov' \) -print0 |
  while IFS= read -r -d '' file; do
    base="$(basename "$file")"
    if git ls-files | awk -F/ '{print $NF}' | grep -Fxq "$base"; then
      continue
    fi
    cp -n "$file" "generated/videos/$base"
    echo "add generated/videos/$base"
  done

for name in logo.png logo-mark.png favicon.png og.jpg crowd.jpg; do
  if [ -f "/workspace/public/$name" ]; then
    if ! git ls-files | awk -F/ '{print $NF}' | grep -Fxq "$name"; then
      cp -n "/workspace/public/$name" "site/$name"
      echo "add site/$name"
    fi
  fi
done
if [ -f /workspace/public/djs/lineup.jpg ] && ! git ls-files | awk -F/ '{print $NF}' | grep -Fxq lineup.jpg; then
  cp -n /workspace/public/djs/lineup.jpg site/djs/lineup.jpg
  echo "add site/djs/lineup.jpg"
fi

git add brand instagram generated source site app-screenshots reference
if git diff --cached --quiet; then
  echo "nothing new"
  exit 0
fi

count="$(git diff --cached --name-only | wc -l | tr -d ' ')"
git commit -m "Add ${count} new media file(s)"
git push origin HEAD
echo "pushed ${count}"
