#!/bin/bash
# Publishes a commit, starts one cloud run on it, waits, and opens its output here.
#   run.sh server <repo> <ref> check|test|release ["<cargo test arguments>"]
#   run.sh app    <repo> <ref> check|web|android [features]
# Two people at once: each sets CI_BRANCH=<own name>, or one run can pick up the other's source.
# Prints the run's summary; full logs land in out/<run id>/. One run at a time per clone.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); kind=$1; repo=$2; ref=$3; mode=$4; extra=${5:-}
R=vedant-aggarwal/chatflow-ios-build
if [ "$kind" = server ]; then bash "$here/publish-server.sh" "$repo" "$ref"; wf=server.yml; args=(-f mode="$mode"); [ -z "$extra" ] || args+=(-f args="$extra")
else bash "$here/publish.sh" "$repo" "$ref"; wf=app.yml; args=(-f mode="$mode"); [ -z "$extra" ] || args+=(-f features="$extra"); fi
at=$(date -u +%Y-%m-%dT%H:%M:%SZ); gh workflow run "$wf" -R $R --ref "${CI_BRANCH:-main}" "${args[@]}"; sleep 6
id=$(gh run list -R $R --workflow "$wf" --branch "${CI_BRANCH:-main}" -L 5 --json databaseId,createdAt -q "[.[]|select(.createdAt>=\"$at\")][-1].databaseId"); echo "run $id"
while [ "$(gh run view "$id" -R $R --json status -q .status 2>/dev/null)" != completed ]; do sleep 15; done
gh run view "$id" -R $R --json conclusion -q .conclusion
gh run view "$id" -R $R --log 2>/dev/null | cut -f3- | cut -c30- | grep -E "FAILED|^passed |^tests exit|^wasm check|^fmt |^ +[0-9]+ error|error(\[|:)|\.(tar\.zst|tgz|apk|aab)" | head -60 || true
bash "$here/fetch.sh" "$id" "$here/out/$id" || true
