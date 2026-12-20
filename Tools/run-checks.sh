#!/bin/zsh
# Compiles the app's sources (without the App entry point) together with each check in Tools/Checks/<name>/main.swift
# and runs them, in parallel. Exits non-zero if one fails.
#   Tools/run-checks.sh [name…]
set -uo pipefail
root=${0:A:h:h}
cd "$root"
sources=(Glyfontix/*.swift)
sources=("${(@)sources:#Glyfontix/GlyfontixApp.swift}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

names=("$@")
[[ ${#names} -eq 0 ]] && names=(${(f)"$(ls -d Tools/Checks/*/ | xargs -n1 basename)"})

for name in $names; do
  (
    flags=(-swift-version 6)
    # A check with @main needs the library entry point.
    grep -q '^@main' "Tools/Checks/$name/main.swift" && flags+=(-parse-as-library)
    if xcrun swiftc $flags "${sources[@]}" "Tools/Checks/$name/main.swift" -o "$work/$name" 2> "$work/$name.build"; then
      "$work/$name" > "$work/$name.out" 2>&1; echo $? > "$work/$name.code"
    else
      echo 1 > "$work/$name.code"; cp "$work/$name.build" "$work/$name.out"
    fi
  ) &
done
wait

result=0
for name in $names; do
  echo "== $name"
  cat "$work/$name.out"
  [[ $(cat "$work/$name.code") -eq 0 ]] || result=1
done
[[ $result -eq 0 ]] && echo "All checks passed." || echo "Some checks failed."
exit $result
