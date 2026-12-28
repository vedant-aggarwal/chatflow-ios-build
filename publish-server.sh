#!/bin/bash
# Encrypts a Chatflow server commit into server.bin and pushes it here. Usage: publish-server.sh <repo> <ref> [branch]
set -euo pipefail
repo=$1; ref=$2; here=$(cd "$(dirname "$0")" && pwd)
sha=$(git -C "$repo" rev-parse "$ref")
git -C "$repo" -c core.autocrlf=false archive --format=tar "$ref" Cargo.toml Cargo.lock rust-toolchain.toml crates migrations deploy tools docs/areas docs/CONTRACT.md | gzip -9 | \
  SRC_KEY="$(cat "$HOME/.chatflow-signing/ios-src.key")" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:SRC_KEY -out "$here/server.bin"
echo "$sha" > "$here/server.txt"
cd "$here" && git add server.bin server.txt && git commit -qm "Server source ${sha:0:12}"
for i in 1 2 3 4 5; do git pull -q --rebase origin "${CI_BRANCH:-main}" 2>/dev/null; git push -q origin "HEAD:${CI_BRANCH:-main}" && break; sleep 3; done
echo "pushed server ${sha:0:12} ($(du -h server.bin | cut -f1))"
