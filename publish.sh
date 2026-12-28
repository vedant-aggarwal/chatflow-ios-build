#!/bin/bash
# Encrypts a chatflow-rs commit into src.bin and pushes it here. Usage: publish.sh <repo> <ref>
set -euo pipefail
repo=$1; ref=$2; here=$(cd "$(dirname "$0")" && pwd)
sha=$(git -C "$repo" rev-parse --short "$ref")
git -C "$repo" archive --format=tar "$ref" | gzip -9 | \
  SRC_KEY="$(cat "$HOME/.chatflow-signing/ios-src.key")" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:SRC_KEY -out "$here/src.bin"
echo "chatflow-rs $sha" > "$here/build.txt"
cd "$here" && git add src.bin build.txt && git commit -qm "Build chatflow-rs $sha"
for i in 1 2 3 4 5; do git pull -q --rebase origin "${CI_BRANCH:-main}" 2>/dev/null; git push -q origin "HEAD:${CI_BRANCH:-main}" && break; sleep 3; done
echo "pushed $sha ($(du -h src.bin | cut -f1))"
