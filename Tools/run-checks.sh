#!/bin/zsh
# Builds the app's sources (without the App entry point) once, then compiles each check in Tools/Checks/<name>/main.swift
# against that build and runs them, in parallel. Exits non-zero if one fails.
#   Tools/run-checks.sh [name…]
set -uo pipefail
root=${0:A:h:h}
cd "$root"
sources=("$root"/Glyfontix/*.swift)
sources=("${(@)sources:#*/GlyfontixApp.swift}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

names=("$@")
[[ ${#names} -eq 0 ]] && names=(${(f)"$(ls -d Tools/Checks/*/ | xargs -n1 basename)"})

if ! (cd "$work" && xcrun swiftc -swift-version 6 -j "$(sysctl -n hw.ncpu)" -module-name Glyfontix -parse-as-library -enable-testing \
      -emit-module -emit-library -static "${sources[@]}" -o libGlyfontix.a) 2> "$work/build"; then
  cat "$work/build"; echo "The app's sources do not compile."; exit 1
fi

for name in $names; do
  (
    flags=(-swift-version 6)
    # A check with @main needs the library entry point.
    grep -q '^@main' "Tools/Checks/$name/main.swift" && flags+=(-parse-as-library)
    mkdir "$work/$name.d"
    { echo '@testable import Glyfontix'; echo "#sourceLocation(file: \"Tools/Checks/$name/main.swift\", line: 1)"; cat "Tools/Checks/$name/main.swift"; } > "$work/$name.d/main.swift"
    if xcrun swiftc $flags -module-name Check -I "$work" -L "$work" -lGlyfontix "$work/$name.d/main.swift" -o "$work/$name" 2> "$work/$name.build"; then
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
