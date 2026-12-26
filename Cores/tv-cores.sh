#!/bin/bash
# Apple TV copies of the built cores: tvOS runs the same arm64 code against the same system libraries,
# so each iOS framework is retagged for tvOS (out-tv) and the tvOS Simulator (out-tvsim). Run after build-cores.sh.
ROOT="$(cd "$(dirname "$0")" && pwd)"
# 8 = the tvOS Simulator platform (vtool has no name for it)
for p in "tvos AppleTVOS out-tv" "8 AppleTVSimulator out-tvsim"; do
  set -- $p; plat=$1 name=$2 dir=$3
  mkdir -p "${ROOT:?}/${dir:?}"
  for fw in "$ROOT"/out/*.framework; do
    n=$(basename "$fw" .framework)
    rm -rf "${ROOT:?}/${dir:?}/${n:?}.framework"; cp -R "$fw" "$ROOT/$dir/"
    xcrun vtool -arch arm64 -set-build-version "$plat" 17.0 17.0 -replace -output "$ROOT/$dir/$n.framework/$n" "$fw/$n" || echo "FAIL $n"
    plutil -replace CFBundleSupportedPlatforms -json "[\"$name\"]" "$ROOT/$dir/$n.framework/Info.plist"
    # The plist's minimum must match the binary's 17.0: MoltenVK's said 14.0 (its iOS build), and App Store Connect
    # refused the tvOS upload ("does not support the minimum OS Version", build 524).
    plutil -replace MinimumOSVersion -string 17.0 "$ROOT/$dir/$n.framework/Info.plist"
  done
done
