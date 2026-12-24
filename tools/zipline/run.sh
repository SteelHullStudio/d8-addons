#!/usr/bin/env bash
# Makes the pose, the sounds and the icons of d8-zipline and puts them in the resource (needs python3, ffmpeg and ImageMagick).
#   FFMPEG=<ffmpeg> MAGICK=<magick> tools/zipline/run.sh <day8-core checkout>
set -e
here=$(cd "$(dirname "$0")" && pwd); out="$here/../../resources/d8-zipline"; tmp=${TMP_AUDIO:-$(mktemp -d)}
python3 "$here/pose.py" "$1"
python3 "$here/sounds.py" "$tmp"
mkdir -p "$out/audio" "$out/icons"
for f in "$tmp"/*.wav; do ${FFMPEG:-ffmpeg} -v error -y -i "$f" -ac 1 -c:a libvorbis -q:a 3 -map_metadata -1 "$out/audio/$(basename "$f" .wav).ogg"; rm "$f"; done
for n in d8ziplineAnchor d8ziplineWinch; do ${MAGICK:-magick} -background none "$here/$n.svg" -resize 160x160 -strip "PNG32:$out/icons/$n.png"; done
ls -l "$out/audio" "$out/icons"
