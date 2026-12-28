#!/usr/bin/env bash
# Build the Pages layout without contacting any deployment service.
set -euo pipefail

python3 scripts/fetch_release_data.py \
  --require local-finance-mart-2023-2025 \
  --require salarizare-ro-draft-2026-07-16 \
  --require salarizare-ro-draft-2026-08-20 \
  --require administrativ-roads --require administrativ-roads-county \
  --require administrativ-edge-paths --require impozit-teren-uat-map
python3 scripts/verify_civic_ui_provenance.py

stage=cf-site/romania-reforms
mkdir cf-site
mkdir -p "$stage/en"
cp site/{index.html,brief.html,privacy.html,favicon.svg} "$stage/"
cp site/en/index.html "$stage/en/"

build() (
  cd "simulators/$1"
  export VITE_BASE="/romania-reforms/$2/"
  npm ci --ignore-scripts
  if [[ $2 == administrative-reform ]]; then npm run lint; fi
  npm run build
  # The other apps include tests in the build command itself.
  case "$2" in
    administrative-reform|justitie|impozit-teren) npm test ;;
  esac
  cp -R dist "$OLDPWD/$stage/$2"
)
build salarizare/app public-pay
build administrativ/web administrative-reform
build justitie/app justitie
build transport/app transport
build impozit-teren/app impozit-teren
build deconcentrare/app deconcentrare
build companii-stat/app companii-stat

python3 scripts/check_site_shell.py "$stage"
printf '/ /romania-reforms/ 302\n' > cf-site/_redirects
python3 scripts/redirect_stubs.py cf-site
