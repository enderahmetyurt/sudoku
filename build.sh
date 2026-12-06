#!/bin/sh
# Export desktop builds with Taylor's Docker images, then add the app icon
# to the macOS bundles and the Windows .exe (Taylor's export has no icon option yet).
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
  # Windows: compile icons/windows.rc (icon + version info) with windres and
  # link it into the .exe by adding it to Taylor's linker flags.
  cmd="./entrypoint.sh"
  if [ "$t" = windows ]; then
    cmd='x86_64-w64-mingw32-windres /app/game/icons/windows.rc -O coff -o /tmp/sudoku_res.o &&
      sed -i "s|@ldflags = \"|@ldflags = \"/tmp/sudoku_res.o |" /app/taylor/rakelib/windows.rake &&
      ./entrypoint.sh'
  fi
  docker run --rm --platform linux/amd64 \
    --mount "type=bind,source=$G,target=/app/game" \
    --mount "type=bind,source=$G/exports,target=/app/game/exports" \
    --env USER_ID="$(id -u)" --env GROUP_ID="$(id -g)" --env EXPORT=$t \
    --entrypoint sh "hellrok/taylor:$img-v0.5.0" -c "$cmd" > /dev/null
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
  # Re-sign the whole bundle (ad-hoc). The binary comes only linker-signed,
  # and adding the icon/plist without sealing them makes macOS report a
  # downloaded app as "damaged".
  codesign --force --deep --sign - "$app"
  codesign --verify --deep --strict "$app"
  rm "$zip"
  # ditto keeps the extended attributes that hold the signatures of the
  # non-code files in Contents/MacOS (assets/); plain zip drops them.
  ditto -c -k --keepParent "$app" "$G/$zip"
  rm -rf "$tmp"
done

ls -la exports
