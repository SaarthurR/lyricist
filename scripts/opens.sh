#!/bin/bash
# GitHub's Mac only, because it opens windows: the built app has to open on the welcome screen and on a song, and stay up.
[ -n "$CI" ] || { echo "opens.sh takes over the screen, so it runs on GitHub only."; exit 2; }
cd "$(dirname "$0")/.." || exit 1
app=build/Build/Products/Debug/Lyricist.app/Contents/MacOS/Lyricist
cat >"$RUNNER_TEMP/window.swift" <<'W'
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as! [[String: Any]]
let big = windows.contains { $0[kCGWindowOwnerPID as String] as? Int == pid && (($0[kCGWindowBounds as String] as? [String: Double])?["Width"] ?? 0) >= 700 }
print(big ? "window" : "none")
W
swiftc -o "$RUNNER_TEMP/window" "$RUNNER_TEMP/window.swift" || exit 1
opens() {   # opens <name> <flags...>
  local name=$1 pid; shift
  "$app" "$@" >"$RUNNER_TEMP/app.log" 2>&1 & pid=$!
  for _ in $(seq 60); do [ "$("$RUNNER_TEMP/window" $pid)" = window ] && break; sleep 0.5; done
  sleep 6
  if kill -0 $pid 2>/dev/null && [ "$("$RUNNER_TEMP/window" $pid)" = window ]; then echo "ok    $name"; kill $pid; wait $pid 2>/dev/null; return 0
  else echo "FAIL  $name"; tail -30 "$RUNNER_TEMP/app.log"; kill $pid 2>/dev/null; exit 1; fi
}
demo="$PWD/docs/demo-cover.png"
opens "welcome screen" -demo "$demo" -glowAsked NO
opens "a song, settings open" -demo "$demo" -glowAsked YES -glowOn YES -settings YES
