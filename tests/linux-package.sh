#!/bin/sh
set -eu
. ./tools/linux-arch.sh
dir=$(mktemp -d)
guide="$PWD/docs/style.md"
cd target/dist
sha256sum -c "$pkg.sha256"
tar -xzf "$pkg" -C "$dir"
cd "$dir"
cmp "$guide" style.md
bin="$dir/installed tools"
sh install.sh "$bin"
run "$bin/parmanu" fmt hello.pr --check
if [ -z "${QEMU:-}" ]; then
    test "$(run "$bin/parmanu" run hello.pr)" = 'Answer: 42'
fi
if sh install.sh "$bin" >/dev/null 2>&1; then exit 1; fi
run "$bin/parmanu" build compiler.pr -o rebuilt
cmp "$bin/parmanu" rebuilt
run ./rebuilt build hello.pr -o hello
test "$(run ./hello)" = 'Answer: 42'
printf 'damaged' >> compiler.pr
if sh install.sh "$dir/invalid" >/dev/null 2>&1; then exit 1; fi
test ! -e "$dir/invalid/parmanu"
echo 'Linux package installation, rebuild and damage checks passed'
