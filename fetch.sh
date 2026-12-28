#!/bin/bash
# Downloads a run's encrypted output and opens it. Usage: fetch.sh <run id> <out dir>
set -euo pipefail
run=$1; out=$2; mkdir -p "$out"; tmp=$(mktemp -d)
gh run download "$run" -R vedant-aggarwal/chatflow-ios-build -D "$tmp"
key=$(cat "$HOME/.chatflow-signing/ios-src.key")
find "$tmp" -name '*.enc' | while read -r f; do n=$(basename "${f%.enc}"); SRC_KEY="$key" openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass env:SRC_KEY -in "$f" -out "$out/$n"; echo "$out/$n ($(du -h "$out/$n" | cut -f1))"; done
rm -rf "$tmp"
