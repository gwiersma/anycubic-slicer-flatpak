#!/usr/bin/env bash
# Bouwt een Flatpak van Anycubic Slicer Next uit de officiële Ubuntu 24.04 .deb.
#
# Gebruik: ./build.sh [opties]
#   --bundle       maak ook een losse .flatpak-bundle (dist/)
#   --no-install   niet lokaal installeren (CI)
#   --check        alleen de nieuwste versie tonen en stoppen
set -euo pipefail

APP_ID=com.anycubic.SlicerNext
RUNTIME=org.gnome.Platform
SDK=org.gnome.Sdk
RUNTIME_VER=50
REPO_URL=https://cdn-platform-slicer.anycubicloud.com/prod

BUNDLE=0 INSTALL=1 CHECK=0
for arg in "$@"; do
  case $arg in
    --bundle) BUNDLE=1 ;;
    --no-install) INSTALL=0 ;;
    --check) CHECK=1 ;;
    *) echo "Onbekende optie: $arg" >&2; exit 2 ;;
  esac
done

HERE=$(cd "$(dirname "$0")" && pwd)
WORK="$HERE/work"
BUILD="$WORK/build"
REPO="$HERE/repo"
DIST="$HERE/dist"

# --- Nieuwste .deb bepalen via de apt-index van Anycubic ---
idx=$(curl -fsSL "$REPO_URL/dists/noble/main/binary-amd64/Packages")
pkg=$(awk -v RS= '/(^|\n)Package: anycubicslicernext\n/ {p=$0} END {print p}' <<<"$idx")
version=$(sed -n 's/^Version: //p' <<<"$pkg")
filename=$(sed -n 's/^Filename: //p' <<<"$pkg")
sha256=$(sed -n 's/^SHA256: //p' <<<"$pkg")
[[ -n $version && -n $filename && -n $sha256 ]] || { echo "Kon pakketindex niet lezen" >&2; exit 1; }
version=${version#*:}  # Debian-epoch ("1:") eraf; een dubbele punt mag niet in een git-tag

if (( CHECK )); then
  echo "$version"
  exit 0
fi
echo ">> Anycubic Slicer Next $version"

has_ref() { flatpak info "$1" >/dev/null 2>&1; }
has_ref "$RUNTIME//$RUNTIME_VER" || flatpak install --user -y flathub "$RUNTIME//$RUNTIME_VER"

mkdir -p "$WORK"
deb="$WORK/$(basename "$filename")"
[[ -f $deb ]] || curl -fL -o "$deb" "$REPO_URL/$filename"
echo "$sha256  $deb" | sha256sum -c -

# --- Uitpakken ---
rm -rf "$WORK/x" "$BUILD"
mkdir -p "$WORK/x"
(cd "$WORK/x" && ar x "$deb" && tar xf data.tar.*)
src="$WORK/x/usr"

# --- Workbench-fix compileren (tegen de runtime-SDK als die er is) ---
fix_so="$WORK/acnext-workbench-fix.so"
if has_ref "$SDK//$RUNTIME_VER"; then
  flatpak run --filesystem="$HERE" --command=gcc "$SDK//$RUNTIME_VER" \
    -shared -fPIC -O2 -o "$fix_so" "$HERE/src/acnext-workbench-fix.c" -ldl
else
  gcc -shared -fPIC -O2 -o "$fix_so" "$HERE/src/acnext-workbench-fix.c" -ldl
fi

# --- Flatpak opbouwen ---
# De binary zoekt zijn resources in <bin-map>/../../resources, vandaar
# /app/usr/bin/AnycubicSlicerNext + /app/resources.
flatpak build-init "$BUILD" "$APP_ID" "$RUNTIME" "$RUNTIME" "$RUNTIME_VER"
f="$BUILD/files"
mkdir -p "$f/bin" "$f/usr/bin" "$f/lib" "$f/share/applications"
install -m755 "$src/bin/AnycubicSlicerNext" "$f/usr/bin/"
cp -a "$src/share/AnycubicSlicerNext/resources" "$f/resources"
cp -a "$src"/lib/*.so "$f/lib/"
install -m644 "$fix_so" "$f/lib/"
install -Dm644 "$src/LICENSE.txt" "$f/share/licenses/$APP_ID/LICENSE.txt"

img="$src/share/AnycubicSlicerNext/resources/images"
for s in 32 128 192; do
  install -Dm644 "$img/AnycubicSlicer_${s}px.png" "$f/share/icons/hicolor/${s}x${s}/apps/$APP_ID.png"
done

# Launcher: wxWidgets/OpenGL draait het stabielst via X11 (XWayland)
cat > "$f/bin/anycubic-slicer-next" <<'EOF'
#!/bin/sh
export GDK_BACKEND=x11
export LD_PRELOAD=/app/lib/acnext-workbench-fix.so${LD_PRELOAD:+:$LD_PRELOAD}
exec /app/usr/bin/AnycubicSlicerNext "$@"
EOF
chmod 755 "$f/bin/anycubic-slicer-next"

sed -e "s|^Icon=.*|Icon=$APP_ID|" \
    -e "s|^Exec=.*|Exec=anycubic-slicer-next %U|" \
    -e "s|^Name=.*|Name=Anycubic Slicer Next|" \
    "$src/share/applications/AnycubicSlicer.desktop" > "$f/share/applications/$APP_ID.desktop"

flatpak build-finish "$BUILD" \
  --command=anycubic-slicer-next \
  --share=ipc --share=network \
  --socket=x11 --socket=pulseaudio \
  --device=dri \
  --filesystem=home --filesystem=/run/media --filesystem=/media \
  --talk-name=org.freedesktop.Notifications \
  --talk-name=org.freedesktop.secrets \
  --env=WEBKIT_DISABLE_DMABUF_RENDERER=1

flatpak build-export --update-appstream --subject="Anycubic Slicer Next $version" \
  "$REPO" "$BUILD" stable

if (( INSTALL )); then
  flatpak remote-add --user --if-not-exists --no-gpg-verify anycubic-local "$REPO"
  if flatpak info --user "$APP_ID" >/dev/null 2>&1; then
    flatpak update --user -y "$APP_ID"
  else
    flatpak install --user -y anycubic-local "$APP_ID//stable"
  fi
fi

if (( BUNDLE )); then
  mkdir -p "$DIST"
  out="$DIST/AnycubicSlicerNext-$version-x86_64.flatpak"
  flatpak build-bundle "$REPO" "$out" "$APP_ID" stable \
    --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo
  echo ">> Bundle: $out"
fi

echo "$version" > "$WORK/VERSION"
echo ">> Klaar ($version). Starten: flatpak run $APP_ID"
