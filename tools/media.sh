#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/media build/loop
cp build/light/projects.png docs/media/projects.png
cp build/dark/college-result.png docs/media/lookup.png
cp build/light/skills.png docs/media/skills.png
i=0
frame(){
 for ((j=0; j<$2; j++)); do
  ln -sf "../dark/$1.png" "$(printf 'build/loop/%04d.png' "$i")"
  i=$((i+1))
 done
}
for id in college studio; do
 frame projects 12
 if [[ "$id" == college ]]; then count=16; else count=13; fi
 for ((n=1;n<=count;n++)); do frame "$(printf '%s%02d' "$id" "$n")" 1; done
 frame "$(printf '%s%02d' "$id" "$count")" 5
 frame "$id-result" 36
done
ffmpeg -loglevel error -y -framerate 10 -i 'build/loop/%04d.png' -filter_complex '[0:v]mpdecimate=hi=1:lo=1:frac=0,split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=none' -fps_mode vfr -t 13.5 -final_delay 360 -loop 0 docs/media/lookup.gif
swift tools/media.swift
ffmpeg -loglevel error -y -framerate 10 -i 'build/social/%04d.png' -vf 'fps=30,format=yuv420p' -c:v libx264 -crf 15 -movflags +faststart build/Skydive-Brain.mp4
