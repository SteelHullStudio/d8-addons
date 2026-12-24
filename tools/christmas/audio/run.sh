#!/usr/bin/env bash
# Makes the carols and sounds of d8-christmas and puts them in the resource as OGG (needs numpy and ffmpeg).
#   PYTHON=<python with numpy> FFMPEG=<ffmpeg> tools/christmas/audio/run.sh [name ...]
set -e
here=$(cd "$(dirname "$0")" && pwd); out="$here/../../../resources/d8-christmas/audio"; tmp=${TMP_AUDIO:-$(mktemp -d)}
"${PYTHON:-python3}" "$here/carols.py" "$tmp" "$@"
mkdir -p "$out"
for f in "$tmp"/*.wav; do n=$(basename "$f" .wav); ${FFMPEG:-ffmpeg} -v error -y -i "$f" -ac 1 -c:a libvorbis -q:a 3 -map_metadata -1 "$out/$n.ogg"; done
du -ch "$out"/*.ogg | tail -1
