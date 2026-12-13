#!/bin/bash
# Builds the files for both stores. Refuses to build an app that cannot sell:
# without the RevenueCat keys the plans page would have nothing to buy.
#
#   tool/release.sh            both stores
#   tool/release.sh android    Google Play only
#   tool/release.sh ios        App Store only
set -euo pipefail
cd "$(dirname "$0")/.."
KEYS=tool/store_keys.json
what=${1:-both}

[ -f "$KEYS" ] || { echo "Missing $KEYS. Run: python3 tool/revenuecat_setup.py"; exit 1; }
need() {
  python3 -c 'import json,sys; k=json.load(open(sys.argv[1])).get(sys.argv[2],""); sys.exit(0 if k.startswith(sys.argv[3]) else 1)' \
    "$KEYS" "$1" "$2" || { echo "$KEYS has no valid $1 (it should start with $2)."; exit 1; }
}

if [ "$what" != ios ]; then
  need REVENUECAT_GOOGLE_KEY goog_
  flutter build appbundle --release --dart-define-from-file="$KEYS"
fi
if [ "$what" != android ]; then
  need REVENUECAT_APPLE_KEY appl_
  flutter build ipa --release --dart-define-from-file="$KEYS"
fi
ls -la build/app/outputs/bundle/release/*.aab build/ios/ipa/*.ipa 2>/dev/null
