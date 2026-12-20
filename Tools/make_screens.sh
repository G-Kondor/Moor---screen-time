#!/bin/zsh
# App Store screenshots from the simulator demo. The debug build must be installed on an iPhone with a 1206 x 2622 screen.
# Tools/make_screens.sh <simulator id>
set -e
U=$1; APP=com.gergokondor.moor; T=$(mktemp -d)
swiftc Tools/frame_screen.swift -o $T/frame & swiftc Tools/tab_bar.swift -o $T/tabs & wait
shoot() { # language, locale, folder, clock, then scene=caption pairs
  local lang=$1 loc=$2 out=AppStore/screenshots/$3 clock=$4 n=1; shift 4; mkdir -p $out
  for pair in "$@"; do
    xcrun simctl status_bar $U override --time "$(date +$clock)" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
    xcrun simctl terminate $U $APP 2>/dev/null || true
    xcrun simctl launch $U $APP -demo ${pair%%=*} -AppleLanguages "($lang)" -AppleLocale $loc >/dev/null
    # Ready once the tab bar is visible and has stopped changing.
    local last= now= tries=0
    while true; do
      xcrun simctl io $U screenshot $T/shot.png >/dev/null 2>&1
      now=$($T/tabs $T/shot.png)
      [[ -n $now && $now == $last ]] && break
      last=$now; tries=$((tries + 1))
      [[ $tries -lt 60 ]] || { echo "${pair%%=*} never settled"; exit 1; }
    done
    $T/frame $T/shot.png "${pair#*=}" $out/$n-${pair%%=*}.png
    n=$((n + 1))
  done
}
shoot en en_US en-US %-I:%M "open=Less scroll.
More discipline." "plan=A little less
every day." "locked=Time’s up
means closed." "waiting=Want more?
Wait one hour." "rules=One total.
A limit for each app." "hours=Mornings and nights
stay yours."
shoot hu hu_HU hu %H:%M "open=Kevesebb görgetés.
Több önfegyelem." "plan=Minden nap
egy kicsit kevesebb." "locked=Ha letelt az idő,
bezárnak." "waiting=Több kell?
Várj egy órát." "rules=Egy közös keret,
és külön appokra is." "hours=A reggel és az este
a tiéd marad."
xcrun simctl terminate $U $APP; xcrun simctl status_bar $U clear; rm -r $T
Tools/scale_screens.sh
