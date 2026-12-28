#!/bin/bash
# Encrypts a commit of the Chatflow website (v1 repo) and puts it on this repo's "sources" release
# (too big for a file in git). Usage: publish-site.sh <repo> <ref>
set -euo pipefail
repo=$1; ref=$2; R=vedant-aggarwal/chatflow-ios-build; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sha=$(git -C "$repo" rev-parse "$ref^{commit}")
git -C "$repo" -c core.autocrlf=false archive --format=tar "$sha" | gzip -6 | \
  SRC_KEY="$(cat "$HOME/.chatflow-signing/ios-src.key")" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:SRC_KEY -out "$tmp/site-$sha.bin"
gh release view sources -R $R >/dev/null 2>&1 || gh release create sources -R $R --prerelease --title "Encrypted sources" --notes "Encrypted archives for the build workflows. Nothing here is readable." >/dev/null
gh release upload sources "$tmp/site-$sha.bin" -R $R --clobber
echo "$sha"
