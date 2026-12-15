#!/bin/zsh -f
emulate -L zsh
set -eu
umask 077
[[ $# == 2 && ( $1 == report || $1 == find || $1 == create || $1 == open ) && -d $2 ]] || {
  print -u2 'Usage: note.zsh report|find|create|open PROJECT_FOLDER'
  exit 2
}
root=${2:A}
[[ $root != / && $root != $HOME && $root != *$'\n'* ]] || { print -u2 'Choose a specific project folder.'; exit 2; }
key=$(printf '%s' "$root" | /usr/bin/shasum -a 256)
base="$HOME/Library/Application Support/Skydive Memory"
dir="$base/${key[1,32]}"
note="$dir/Project memory.txt"
[[ ! -L $base && ! -L $dir && ! -L $note ]] || { print -u2 'Unexpected link in memory path.'; exit 3; }
if [[ $1 == report ]]; then
  report="$dir/Learned workflows.txt"
  [[ -f $report && ! -L $report ]] || { print 'No report for this project.'; exit 1; }
  print -r -- "$report"
  exit 0
fi
if [[ ! -e $note ]]; then
  if [[ $1 == find ]]; then print 'No saved memory for this folder.'; exit 1; fi
  /bin/mkdir -p "$dir"
  temp=$(/usr/bin/mktemp "$dir/draft.XXXXXX")
  trap '/bin/rm -f "$temp"' EXIT
  cat > "$temp" <<CARD
PROJECT   /   ${root:t}
Folder   $root

RESUME
Last verified
Next step
Open question

WORKING FILES
Source
Destination

REPEATABLE WORKFLOWS
Name • steps • final check

REMEMBER FOR NEXT TIME
Confirmed corrections and preferences

LAST UPDATED
CARD
  /bin/ln "$temp" "$note" 2>/dev/null || [[ -f $note ]]
fi
[[ -f $note && ! -L $note ]] || exit 3
print -r -- "$note"
if [[ $1 == open ]]; then /usr/bin/open -a TextEdit "$note"; fi
