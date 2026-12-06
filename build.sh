#!/bin/sh
# Export desktop builds with Taylor's Docker images, then add the app icon
# to the macOS bundles (Taylor's export has no icon option yet).
set -e
cd "$(dirname "$0")"
G="$PWD"
rm -rf exports && mkdir -p exports

for t in osx/apple osx/intel windows linux; do
  case $t in
    osx/*) img=osx ;;
    *) img=$t ;;
  esac
  echo "=== $t"
  docker run --rm --platform linux/amd64 \
    --mount "type=bind,source=$G,target=/app/game" \
    --mount "type=bind,source=$G/exports,target=/app/game/exports" \
    --env USER_ID="$(id -u)" --env GROUP_ID="$(id -g)" --env EXPORT=$t \
    "hellrok/taylor:$img-v0.5.0" > /dev/null
done

for arch in apple intel; do
  zip="exports/Sudoku-osx-$arch-v0.0.1.zip"
  tmp="$(mktemp -d)"
  unzip -q "$zip" -d "$tmp"
  app="$tmp/Sudoku-$arch.app"
  mkdir -p "$app/Contents/Resources"
  cp icons/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$app/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Add :CFBundleName string Sudoku" "$app/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Add :CFBundlePackageType string APPL" "$app/Contents/Info.plist"
  rm "$zip"
  (cd "$tmp" && zip -qry "$G/$zip" "Sudoku-$arch.app")
  rm -rf "$tmp"
done

ls -la exports
