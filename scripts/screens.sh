#!/bin/bash
# screens.sh <Arouma.app> <folder> : pictures of every page from the iPhone simulator, in Arabic, Turkish and English. Needs a Mac.
# SIM: another simulator, LANGS: only these languages, PAGES: only these pages (the first one waits for the drawing).
set -e
APP=$1; OUT=$2; mkdir -p "$OUT"; ID=com.ceude.arouma
SIM=${SIM:-$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=[(k,v) for k,l in json.load(sys.stdin)['devices'].items() if 'iOS' in k for v in l if v['name'].startswith('iPhone')]
best=max(k for k,_ in d); c=[v for k,v in d if k==best]
print(next((v for v in c if v['name'].endswith('Pro')),c[0])['udid'])")}
xcrun simctl boot "$SIM" 2>/dev/null || true; xcrun simctl bootstatus "$SIM" > /dev/null
xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$SIM" "$APP"
shot() {   # language, page, seconds, shop
  xcrun simctl terminate "$SIM" $ID 2>/dev/null || true
  xcrun simctl launch "$SIM" $ID -test-language $1 -test-page $2 -test-shop ${4:-none} ${FAMILY:+-test-family "$FAMILY"} > /dev/null
  sleep $3; xcrun simctl io "$SIM" screenshot --type=png "$OUT/$1-$2${4:+-$4}.png" > /dev/null 2>&1 || echo "no picture: $1 $2"
}
if [ -n "$PAGES" ]; then
  for l in ${LANGS:-ar tr en}; do shot $l tree 40; for p in $PAGES; do case $p in artwork-*|offer*|shop|phrase-*|ornaments|wall*|check|relation|collection|buy|person-card) shot $l $p 10;; *) shot $l $p 4;; esac; done; done
  ls "$OUT" | wc -l; exit 0
fi
for l in ${LANGS:-ar tr en}; do
  # the first pages that draw take longer; later ones find the drawing ready
  shot $l tree 45
  for p in welcome start offer first add paste import names search person person-edit branches branch-review settings buy; do case $p in offer) shot $l $p 15;; *) shot $l $p 5;; esac; done
  for p in offer-grown shop family-menu family-menu-one person-card relation branch-in collection artwork-mahtut artwork-najd artwork-sadu artwork-layl artwork-shamsa artwork-nakhla phrase phrase-verse phrase-own ornaments wall wall-desk wall-huge wall-own check check-mural buying-one buying-all; do shot $l $p ${WAIT:-22}; done
  [ $l = ar ] && shot $l daughters 22; [ $l != ar ] && shot $l script 6
  shot $l files 5; shot $l files 12 all; shot $l shop 22 one; shot $l settings 5 one
  # for the pictures of the App Store (Store/pictures/make.js): a family of 300 names, as a buyer sees it
  FAMILY=$(cd "$(dirname "$0")/.." && pwd)/Store/pictures/family-$l.json
  shot $l tree 60 all; shot $l relation 75 all; shot $l wall 75 all; for p in paste-full branches; do shot $l $p 8 all; done
  FAMILY=
done
xcrun simctl spawn "$SIM" log show --last 60m --style compact --predicate "process == \"Arouma\" AND messageType >= 16" 2>/dev/null | tail -200 > "$OUT/log.txt" || true
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i arouma >> "$OUT/log.txt" || true
ls "$OUT" | wc -l
