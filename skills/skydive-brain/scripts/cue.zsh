#!/bin/zsh -f
set -eu
file="$HOME/Library/Application Support/Skydive Brain/cue.json"
if [[ -f $file && ! -L $file ]]; then
  cue=$(/bin/cat "$file")
  end=$(print -r -- "$cue" | /usr/bin/plutil -extract expires raw -o - - 2>/dev/null) || end=0
  now=$(/bin/date +%s)
  if [[ $end =~ '^[0-9]+([.][0-9]+)?$' ]] && (( end > now && end <= now+91 )); then
    print -r -- "$cue"
    exit 0
  fi
fi
print 'No current suggestion.'
