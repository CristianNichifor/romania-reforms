#!/usr/bin/env bash
# The digest covers the staged Pages layout, including the project prefix.
set -euo pipefail

out=${1:?new output directory required}
[[ $GITHUB_REPOSITORY == CristianNichifor/romania-reforms ]]
[[ $GITHUB_REF == refs/heads/dev ]]
[[ $GITHUB_SHA =~ ^[0-9a-f]{40}$ && $GITHUB_SHA == "$(git rev-parse HEAD)" ]]
[[ $GITHUB_RUN_ID =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
[[ -d cf-site && ! -L cf-site ]]
bad=$(find cf-site \( ! -type f ! -type d -o -type f -size +25M -o -name '.env*' -o -name .git \) -print -quit)
if [[ -n "$bad" ]]; then
  echo "Refusing unsafe or oversized entry: $bad" >&2
  exit 1
fi

mkdir -- "$out"
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --hard-dereference \
  -C cf-site -czf "$out/candidate.tar.gz" .
verify=$(mktemp -d)
trap 'rm -rf -- "$verify"' EXIT
tar -xzf "$out/candidate.tar.gz" -C "$verify"
diff -qr cf-site "$verify"
grep -Fxq '/ /romania-reforms/ 302' "$verify/_redirects"
python3 scripts/check_candidate.py "$verify/romania-reforms"
digest=$(sha256sum < "$out/candidate.tar.gz")
jq -n --arg hash "${digest%% *}" '{
  schema: 1, repository: env.GITHUB_REPOSITORY, source_ref: env.GITHUB_REF,
  commit: env.GITHUB_SHA, artifact_sha256: $hash, gate: "staging",
  run_id: env.GITHUB_RUN_ID, run_attempt: env.GITHUB_RUN_ATTEMPT
}' > "$out/candidate.json"
