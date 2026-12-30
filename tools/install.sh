#!/bin/sh
set -eu
bin=${1:-"$HOME/.local/bin"}
src=$(dirname -- "$0")
(cd "$src" && sha256sum -c SHA256SUMS)
mkdir -p -- "$bin"
tmp=$(mktemp "$bin/.parmanu.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
install -m 755 -- "$src/parmanu" "$tmp"
# A hard link fails atomically if the destination exists.
ln -T -- "$tmp" "$bin/parmanu"
printf 'Installed %s/parmanu (target windows-x64)\n' "$bin"
