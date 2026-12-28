#!/usr/bin/env bash
set -euo pipefail
out=${1:?candidate directory required}
hash=$(sha256sum < "$out/candidate.tar.gz")
jq -e --arg hash "${hash%% *}" '. == {
  schema: 1, repository: env.GITHUB_REPOSITORY, source_ref: env.GITHUB_REF,
  commit: env.GITHUB_SHA, artifact_sha256: $hash, gate: "staging",
  run_id: env.GITHUB_RUN_ID, run_attempt: env.GITHUB_RUN_ATTEMPT
}' "$out/candidate.json" >/dev/null

# Guard against packaging other refs, invalid provenance, links or overwriting a run.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
reject() {
  if "$@"; then echo "Unexpected packaging success" >&2; exit 1; fi
}
reject bash scripts/package-candidate.sh "$out"
for invalid in GITHUB_REF=refs/heads/main GITHUB_RUN_ID=0 GITHUB_RUN_ATTEMPT=01 \
               GITHUB_SHA=bad GITHUB_REPOSITORY=another/repository; do
  reject env "$invalid" bash scripts/package-candidate.sh "$tmp/rejected"
  [[ ! -e "$tmp/rejected" ]]
done
mkdir "$tmp/cf-site"
ln -s "$out" "$tmp/cf-site/linked"
export GIT_DIR="$(git rev-parse --absolute-git-dir)"
script="$PWD/scripts/package-candidate.sh"
cd "$tmp"
reject bash "$script" "$tmp/rejected"
[[ ! -e "$tmp/rejected" ]]
