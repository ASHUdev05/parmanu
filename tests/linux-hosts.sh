#!/bin/sh
# Run from the repository root on Linux x64 with qemu-aarch64 available.
set -eu
dir=$(mktemp -d)
for arch in x86_64 aarch64; do
    pkg="parmanu-0.1.0-dev-linux-$arch-to-windows-x64.tar.gz"
    (cd target/dist && sha256sum -c "$pkg.sha256")
    host="$dir/$arch"
    mkdir "$host"
    tar -xzf "target/dist/$pkg" -C "$host"
    sh "$host/install.sh" "$host/test bin"
    if sh "$host/install.sh" "$host/test bin" >/dev/null 2>&1; then exit 1; fi
    compiler="$host/test bin/parmanu"
    set -- "$compiler"
    if [ "$arch" = aarch64 ]; then set -- "${QEMU:-qemu-aarch64}" "$compiler"; fi
    "$@" version
    "$@" check "$host/hello.pr"
    "$@" build "$host/hello.pr" -o "$host/hello.exe"
    "$@" build "$host/compiler.pr" -o "$host/rebuilt.exe"
    cmp "$host/rebuilt.exe" target/parmanu.exe
    if "$@" check tests/fail/field_alias.pr 2>"$host/error"; then exit 1; fi
    grep 'field is exclusively borrowed' "$host/error"
    for sample in examples/*.pr; do
        image="$(basename "$sample").exe"
        "$@" build "$sample" -o "$host/$image"
        if [ "$arch" = aarch64 ]; then cmp "$dir/x86_64/$image" "$host/$image"; fi
    done
    "$@" test examples/unit.pr -o "$host/tests.exe"
    for invalid in tests/fail/*.pr tests/type-error.pr; do
        if "$@" check "$invalid" 2>"$host/error"; then
            echo "Unexpectedly accepted $invalid" >&2
            exit 1
        fi
        grep -q '^error at byte ' "$host/error"
    done
done
cmp "$dir/x86_64/tests.exe" "$dir/aarch64/tests.exe"
cmp "$dir/x86_64/hello.exe" "$dir/aarch64/hello.exe"
echo 'Both Linux hosts reproduced the Windows compiler'
