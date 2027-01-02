#!/bin/sh
# Run from the repository root with Zig on PATH. Pass the compiler command,
# optionally prefixed by an emulator, e.g. qemu-aarch64 target/linux-arm64/parmanu.
set -eu
if [ "$#" -eq 0 ]; then set -- parmanu; fi
work=$(mktemp -d target/link-test.XXXXXXXX)
trap 'rm -f "$work/program example.exe" "$work/entry point.c" "$work/log"; rmdir "$work"' EXIT
out="$work/program example.exe"
src="$work/entry point.c"
cp tests/ffi/imports.c "$src"

reject() {
	if "$@" >"$work/log" 2>&1; then
		echo "unexpected success: $*" >&2
		exit 1
	fi
	test ! -e "$out.link"
}

reject "$@" build examples/shop -o "$out" --link "$src"
reject "$@" build examples/ffi/imports.pr -o "$out" --target linux-x64-obj --link "$src"
reject "$@" build examples/ffi/imports.pr -o "$out" --link @flags.c
reject "$@" build examples/ffi/imports.pr -o "$out" --link tests/ffi/caller.c
grep -q 'link failed' "$work/log"
test ! -e "$out"
printf 'preserve' >"$out"
reject "$@" build examples/ffi/imports.pr -o "$out" --link "$src"
test "$(cat "$out")" = preserve
rm "$out"
"$@" build examples/ffi/imports.pr -o "$out" --link "$src"
test ! -e "$out.link"
if [ "$#" -eq 2 ]; then "$1" "$out"; else "$out"; fi
echo "Linked C program, argument validation, cleanup and output preservation passed"
