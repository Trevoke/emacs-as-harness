#!/bin/sh
# Take the harness itself through every way the lesson can go, and write what it said to trial.json.
# usage: EMACS=emacs HARNESS=folder-of-the-harness sh run.sh     (bwrap and git must be in PATH)
# Each way has an empty home of its own in a new folder under TMPDIR, which is left there.
here=$(cd "$(dirname "$0")" && pwd); emacs=${EMACS:-emacs}; homes=$(mktemp -d); out=$here/trial.json
n=0; comma=
one() { env -i HOME="$home" LANG=C.UTF-8 PATH="$PATH" TMPDIR="$homes" WAY="$1" "$emacs" -Q --batch -L "$HARNESS" -l "$here/trial.el" 2>>"$homes/errors"; }
printf '[\n' > "$out"
for code in 0 1 2; do for also in 0 1; do for before in 0 1; do for answer in 1 2; do
for edited in 0 1; do for off in 0 1; do for restart in 0 1; do for again in 0 1; do
  # Without a kept file there is none to edit; without an edit there is nothing to approve again.
  [ $answer$before$edited = 201 ] && continue
  [ $edited$again = 01 ] && continue
  n=$((n+1)); home=$homes/$n; mkdir -p "$home/.emacs.d"
  printf '[user]\n name = trial\n email = trial\n' > "$home/.gitconfig"
  way="$code $also $before $answer $edited $off $restart $again"
  first=$(one "first $way"); next=null; [ $restart = 1 ] && next=$(one "next $way")
  printf '%s{"way":"%s","first":%s,"next":%s}' "$comma" "$way" "${first:-null}" "${next:-null}" >> "$out"; comma=',
'
done; done; done; done; done; done; done; done
printf '\n]\n' >> "$out"; echo "$n ways"; cat "$homes/errors" 2>/dev/null | sort | uniq -c | head
