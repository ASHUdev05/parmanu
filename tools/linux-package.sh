#!/bin/sh
# Package a native Linux compiler only after verifying its fixed point.
set -eu
sh tests/linux-native.sh
dist="$PWD/target/dist"
mkdir -p "$dist"
stage=$(mktemp -d)
install -m 755 target/linux-x64/parmanu tools/install.sh "$stage"
install -m 644 target/linux-x64/compiler.pr examples/hello.pr docs/install.md docs/status.md "$stage"
cd "$stage"
test "$(./parmanu version)" = 'Parmanu 0.1.0-dev (linux-x64)'
pkg=parmanu-0.1.0-dev-linux-x86_64.tar.gz
sha256sum parmanu compiler.pr hello.pr install.md status.md install.sh > SHA256SUMS
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -czf "$dist/$pkg" \
    SHA256SUMS compiler.pr hello.pr install.md install.sh parmanu status.md
cd "$dist"
sha256sum "$pkg" > "$pkg.sha256"
echo "Built $pkg"
