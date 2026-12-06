#!/usr/bin/env bash
# Fetches the latest release bundle from GitHub and imports it into the local
# Flatpak repo (remote "anycubic-local"). After that, `flatpak update` just works.
set -euo pipefail

GH_REPO=${GH_REPO:-gwiersma/anycubic-slicer-flatpak}
APP_ID=com.anycubic.SlicerNext
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO="$HERE/repo"
STATE="$HERE/work/synced-release"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

tag=$(gh release view --repo "$GH_REPO" --json tagName --jq .tagName)
if [[ -f $STATE && $(<"$STATE") == "$tag" && ${1:-} != --force ]]; then
  echo "Already up to date ($tag)"
  exit 0
fi

echo ">> Fetching $tag"
gh release download "$tag" --repo "$GH_REPO" --dir "$TMP" --pattern '*.flatpak' --pattern '*.sha256'
(cd "$TMP" && sed "s|  .*/|  |" ./*.sha256 | sha256sum -c -)

if [[ ! -f $REPO/config ]]; then  # empty OSTree repo, without the ostree CLI
  mkdir -p "$REPO"/{objects,tmp,state,extensions,refs/heads,refs/mirrors,refs/remotes}
  printf '[core]\nrepo_version=1\nmode=archive-z2\n' > "$REPO/config"
fi
flatpak build-import-bundle --update-appstream "$REPO" "$TMP"/*.flatpak

flatpak remote-add --user --if-not-exists --no-gpg-verify anycubic-local "$REPO"
flatpak remote-modify --user --url="file://$REPO" anycubic-local  # in case the repo moved
mkdir -p "$(dirname "$STATE")"
echo "$tag" > "$STATE"
echo ">> $tag is in the local repo. Install/update: flatpak update"

if command -v notify-send >/dev/null; then
  notify-send -i "$APP_ID" "Anycubic Slicer Next" "New version $tag available (flatpak update)" || true
fi
