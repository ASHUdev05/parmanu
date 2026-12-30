#!/bin/sh
# Package a native Linux compiler only after verifying its fixed point.
set -eu
. ./tools/linux-arch.sh
sh tests/linux-native.sh "$arch"
dist="$PWD/target/dist"
mkdir -p "$dist"
stage=$(mktemp -d)
install -m 755 "target/linux-$arch/parmanu" tools/install.sh "$stage"
install -m 644 "target/linux-$arch/compiler.pr" examples/hello.pr docs/install.md docs/status.md docs/style.md "$stage"
cd "$stage"
test "$(run ./parmanu version)" = "Parmanu 0.1.0-dev.2 (linux-$arch)"
sha256sum parmanu compiler.pr hello.pr install.md status.md style.md install.sh > SHA256SUMS
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -czf "$dist/$pkg" \
    SHA256SUMS compiler.pr hello.pr install.md install.sh parmanu status.md style.md
cd "$dist"
sha256sum "$pkg" > "$pkg.sha256"
echo "Built $pkg"
