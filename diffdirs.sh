#!/usr/bin/env zsh
# Diff every file that exists in both folders. Identical files and files present in only one folder are skipped.
# Only <dir1> is walked, so `diffdirs.sh mac2 ~` stays fast.
# Usage: diffdirs.sh <dir1> <dir2>
a=${1:?usage: diffdirs.sh <dir1> <dir2>}
b=${2:?usage: diffdirs.sh <dir1> <dir2>}
n=0
(cd "$a" && find . -type f | sed 's|^\./||') | sort | while IFS= read -r f; do
  [ -f "$b/$f" ] || continue
  diff -u "$a/$f" "$b/$f" && continue
  n=$((n + 1))
done
echo "$n file(s) differ"
