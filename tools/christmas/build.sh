#!/usr/bin/env bash
# d8-christmas: from nothing to data/d8christmas.unity3d. Needs Blender 5.2 and Unity 2022.3.62f3 (built-in pipeline).
#   BLENDER=... UNITY=<script that starts Unity> PROJECT=<empty Unity project> XMAS_OUT=<work folder> tools/christmas/build.sh [models|bundle] [names]
# models: the models and their textures (all, or only the names given). bundle: puts them together in Unity.
set -e
here="$(cd "$(dirname "$0")" && pwd)"; res="$here/../../resources/d8-christmas"; what="${1:-all}"; [ $# -gt 0 ] && shift
export XMAS_OUT="${XMAS_OUT:?set XMAS_OUT to a work folder}"
if [ "$what" != bundle ]; then "${BLENDER:-blender}" -b -P "$here/models/build.py" -- "$@"; fi
if [ "$what" != models ]; then
  mkdir -p "${PROJECT:?set PROJECT to a Unity project}/Assets/Editor"; cp "$here/unity/XmasTool.cs" "$PROJECT/Assets/Editor/"
  "${UNITY:?set UNITY}" "$PROJECT" -force-vulkan -buildTarget Win64 -executeMethod XmasTool.All -xmasSrc "$XMAS_OUT" -xmasAudio "$(cd "$res/audio" && pwd)"
  mkdir -p "$res/data"; cp "$XMAS_OUT/bundle/d8christmas.unity3d" "$res/data/"
  # the game opens a bundle once: its blocks and the air drop get a copy with an inner name of its own
  python3 "$here/../bundle_copy.py" "$res/data/d8christmas.unity3d" "$res/content/d8xmasworld.unity3d" d8xmasworld
  ls -la "$res/data/"
fi
