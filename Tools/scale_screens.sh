#!/bin/zsh
# Copies the App Store screenshots in the two larger sizes App Store Connect may ask for.
set -e
for dir in AppStore/screenshots/{en-US,hu}; do
  for size in 6.9-inch:1320:2868 6.5-inch:1284:2778; do
    IFS=: read -r name w h <<< $size
    mkdir -p $dir/$name
    for f in $dir/*.png; do
      sips --resampleWidth $w $f --out $dir/$name/${f:t} >/dev/null
      sips -c $h $w $dir/$name/${f:t} >/dev/null
    done
  done
done
