#!/usr/bin/env bash
# Makes the carols of d8-radio (and the sounds of d8-christmas) and puts them in the resource as OGG (needs numpy and ffmpeg).
#   PYTHON=<python with numpy> FFMPEG=<ffmpeg> tools/carols/run.sh [name ...]
set -e
here=$(cd "$(dirname "$0")" && pwd); out="$here/../../resources/d8-radio/audio"; tmp=${TMP_AUDIO:-$(mktemp -d)}
"${PYTHON:-python3}" "$here/carols.py" "$tmp" "$@"
mkdir -p "$out"
# only the songs go into d8-radio, as audio/carol-<name>.ogg; the short sounds belong to d8-christmas
songs=" silent_night jingle_bells deck_the_halls o_tannenbaum we_wish_you god_rest_ye joy_to_the_world auld_lang_syne "
for f in "$tmp"/*.wav; do
  n=$(basename "$f" .wav)
  case "$songs" in *" $n "*) ;; *) continue ;; esac
  ${FFMPEG:-ffmpeg} -v error -y -i "$f" -ac 1 -c:a libvorbis -q:a 3 -map_metadata -1 "$out/carol-${n//_/-}.ogg"
done
du -ch "$out"/carol-*.ogg | tail -1
