#!/bin/sh
set -eu
pkg=parmanu-0.1.0-dev-linux-x86_64.tar.gz
dir=$(mktemp -d)
cd target/dist
sha256sum -c "$pkg.sha256"
tar -xzf "$pkg" -C "$dir"
cd "$dir"
bin="$dir/installed tools"
sh install.sh "$bin"
if sh install.sh "$bin" >/dev/null 2>&1; then exit 1; fi
"$bin/parmanu" build compiler.pr -o rebuilt
cmp "$bin/parmanu" rebuilt
./rebuilt build hello.pr -o hello
test "$(./hello)" = 'Answer: 42'
printf 'damaged' >> compiler.pr
if sh install.sh "$dir/invalid" >/dev/null 2>&1; then exit 1; fi
test ! -e "$dir/invalid/parmanu"
echo 'Linux package installation, rebuild and damage checks passed'
