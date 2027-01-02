#!/bin/sh
# Run from the repository root with Zig on PATH. Pass the compiler command,
# optionally prefixed by an emulator, e.g. qemu-aarch64 target/linux-arm64/parmanu.
set -eu
if [ "$#" -eq 0 ]; then set -- parmanu; fi
work=$(mktemp -d target/link-test.XXXXXXXX)
trap 'rm -f "$work/program example.exe" "$work/entry point.c" "$work/log" "$work/main.pr" "$work/entry.o" "$work/arrays.o" "$work/libmeasure.a"; rmdir "$work"' EXIT
out="$work/program example.exe"
src="$work/entry point.c"
cp tests/ffi/imports.c "$src"

"$@" build examples/ffi/procedures.pr -o "$out" --link tests/ffi/procedures.c
if [ "$#" -eq 2 ]; then "$1" "$out"; else "$out"; fi
rm "$out"

reject() {
	if "$@" >"$work/log" 2>&1; then
		echo "unexpected success: $*" >&2
		exit 1
	fi
	test ! -e "$out.link"
}

cp tests/ffi/arrays.c "$src"
case $("$@" version) in
	*windows-x64*) triple=x86_64-windows-gnu; host=windows-x64 ;;
	*linux-x64*) triple=x86_64-linux-musl; host=linux-x64 ;;
	*linux-arm64*) triple=aarch64-linux-musl; host=linux-arm64 ;;
	*) exit 1 ;;
esac
zig cc -target "$triple" -Wall -Wextra -Werror -c tests/ffi/entry.c -o "$work/entry.o"
zig cc -target "$triple" -Wall -Wextra -Werror -c "$src" -o "$work/arrays.o"
zig ar rcs "$work/libmeasure.a" "$work/arrays.o"
reject "$@" build examples/ffi/multiple.pr -o "$out" --link-lib ../measure
reject "$@" build examples/ffi/multiple.pr -o "$out" --link-dir "$work"
reject "$@" build examples/ffi/multiple.pr -o "$out" --link-option -o
reject "$@" build examples/ffi/multiple.pr -o "$out" --link-option gc-sections --link-option no-gc-sections
reject "$@" build examples/ffi/multiple.pr -o "$out" --link-dir "$work" --link-lib missing_measure
test ! -e "$out"
for policy in gc-sections no-gc-sections; do
	"$@" build examples/ffi/multiple.pr -o "$out" --link "$work/entry.o" --link-dir "$work" --link-lib measure --link-option "$policy"
	if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
	test "$(printf '%s' "$actual" | tr -d '\r')" = 42
	rm "$out"
done
if [ "$host" = windows-x64 ]; then
	# This immediate is PCASEGCA in the x64 object. Test the actual section
	# policy and staging cleanup, even if the driver accepts both flags.
	printf 'unsigned long long probe(void) { return 0x4143474553414350ULL; }\n' >"$src"
	zig cc -target "$triple" -ffunction-sections -c "$src" -o "$work/arrays.o"
	grep -aq PCASEGCA "$work/arrays.o"
	for policy in gc-sections no-gc-sections; do
		"$@" build examples/ffi/entry.pr -o "$out" --link "$work/entry.o" --link "$work/arrays.o" --link-option "$policy"
		if [ "$policy" = no-gc-sections ]; then
			grep -aq PCASEGCA "$out"
		elif grep -aq PCASEGCA "$out"; then
			exit 1
		fi
		test ! -e "$out.link"
		rm "$out"
	done
	cp tests/ffi/arrays.c "$src"
fi
reject "$@" build examples/ffi/multiple.pr -o "$out" --link "$work/entry.o" --link "$work/log"
grep -q 'expects a .c' "$work/log"
reject "$@" build examples/ffi/multiple.pr -o "$out" --link "$work/libmeasure.a"
test ! -e "$out"
"$@" build examples/ffi/multiple.pr -o "$out" --link "$work/entry.o" --link "$work/libmeasure.a"
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 42
rm "$out"
# Exercise the last argument slot with a target and a named archive only.
zig ar rcs "$work/libmeasure.a" "$work/entry.o"
check_limit() {
	set -- "$@" build examples/ffi/multiple.pr -o "$out" --target "$host"
	n=0
	while [ "$n" -lt 11 ]; do
		set -- "$@" --link-dir "$work"
		n=$((n + 1))
	done
	reject "$@" --link-lib measure --link-option gc-sections
	test ! -e "$out"
	"$@" --link-lib measure
}
check_limit "$@"
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 42
rm "$out"
reject "$@" build examples/ffi/multiple.pr -o "$out" --link tests/ffi/entry.c --link
reject "$@" build examples/ffi/multiple.pr -o "$out" --link tests/ffi/entry.c --link @flags.c
reject "$@" build examples/ffi/multiple.pr -o "$out" --link tests/ffi/entry.c --link "$work/missing.c"
test ! -e "$out"
"$@" build examples/ffi/multiple.pr -o "$out" --link tests/ffi/entry.c --link "$src"
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 42
rm "$out"
cp tests/ffi/imports.c "$src"

for package in examples/shop examples/ffi/meter; do
	"$@" build "$package" -o "$out" --link tests/ffi/entry.c
	if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
	test "$(printf '%s' "$actual" | tr -d '\r')" = 42
	rm "$out"
done
printf 'package main\nfn main() { unknown() }\n' >"$work/main.pr"
reject "$@" build "$work" -o "$out" --link "$src"
grep -q 'main.pr' "$work/log"
grep -q 'unknown function' "$work/log"
test ! -e "$out"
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
rm "$out"
"$@" build examples/ffi/entry.pr -o "$out" --link tests/ffi/entry.c
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 42
rm "$out"

# A bare return exits successfully before the failing C call.
cat >"$work/main.pr" <<'EOF'
package main
extern "C" fn report(int value) -> int;
fn main() {
	n := 0
	int total = 0
	for {
		n += 1
		if n == 1 { continue }
		total += n
		if n == 4 { break }
	}
	let f64 x = 1.5
	bool valid = x == 1.5 && total == 9
	if valid && report(total + 33) == 42 { return }
	report(0)
}
EOF
"$@" build "$work/main.pr" -o "$out" --link tests/ffi/entry.c
if [ "$#" -eq 2 ]; then "$1" "$out"; else "$out"; fi
rm "$out"

bad_entry() {
	body=$1
	message=$2
	shift 2
	printf '%s\n' 'package main' 'extern "C" fn advance_value(inout int value, int step) -> int;' "$body" >"$work/main.pr"
	reject "$@" build "$work/main.pr" -o "$out" --link tests/ffi/entry.c
	grep -F "$message" "$work/log" | grep -q 'line 3, column'
	test ! -e "$out"
}
bad_entry 'fn main(int x) {}' 'expected fn main()' "$@"
bad_entry 'fn main() -> int { 0 }' 'expected fn main()' "$@"
bad_entry 'pub fn main() -> int { 0 }' 'use fn main()' "$@"
bad_entry 'fn main() { return 1 }' 'type mismatch' "$@"
bad_entry 'fn main() { let x = 1; advance_value(&x, 1) }' 'expected mutable binding' "$@"
bad_entry 'fn main() { int x = 1; advance_value(&x, x) }' 'exclusively borrowed' "$@"
bad_entry 'fn main() { int x = 1; advance_value(&x, 1.5) }' 'type' "$@"
bad_entry 'fn main() { missing() }' 'unknown function' "$@"
bad_entry 'extern "C" fn reset_value(inout int n); fn main() { int n = 1; let x = reset_value(&n) }' 'expected a value' "$@"
bad_entry 'pub fn invalid() { 42 }' 'type mismatch' "$@"
bad_entry 'extern "C" fn read_pair(inout int[2] a); fn main() { int[1] a = [1]; read_pair(&a) }' 'C buffer length mismatch' "$@"
bad_entry 'extern "C" fn use_array(inout int[] a); fn main() { let a = [1, 2]; use_array(&a) }' 'expected mutable binding' "$@"
bad_entry 'extern "C" fn use_array(inout int[] a); fn main() { bool[1] a = [true]; use_array(&a) }' 'expected an int array' "$@"
bad_entry 'extern "C" fn pair(inout int[] a, inout int[] b); fn main() { int[2] a = [1, 2]; pair(&a, &a) }' 'overlapping exclusive borrows' "$@"
bad_entry 'extern "C" fn pair(inout int[] a, int b); fn main() { int[2] a = [1, 2]; pair(&a, a[0]) }' 'exclusively borrowed' "$@"
bad_entry 'fn work() { int n = 0; advance_value(&n, 1) } fn main() { scope { spawn work() } }' 'external calls are unavailable in workers' "$@"

"$@" build examples/ffi/arrays.pr -o "$out" --link tests/ffi/arrays.c
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 'true
3 6 1
10 5 6 7
10'
rm "$out"

"$@" build examples/ffi/runtime.pr -o "$out" --link tests/ffi/entry.c
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 'योग: 52
2
ready'
rm "$out"

# Exercise the C ABI in both directions in a runtime-backed executable.
sed 's/int main(void)/int64_t check_results(void)/' tests/ffi/results.c >"$src"
sed '/^extern "C" fn calibrate/i\
extern "C" fn check_results() -> int;' examples/ffi/results.pr >"$work/main.pr"
printf '\nfn main() { io.println(check_results()) }\n' >>"$work/main.pr"
"$@" build "$work/main.pr" -o "$out" --link "$src"
if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
test "$(printf '%s' "$actual" | tr -d '\r')" = 0
rm "$out"

# Compare channel wakeups and resource cleanup with the standalone runtime.
for name in blocking destruction checked; do
	"$@" build "examples/$name.pr" -o "$out"
	if [ "$#" -eq 2 ]; then expected=$("$1" "$out"); else expected=$("$out"); fi
	rm "$out"
	"$@" build "examples/$name.pr" -o "$out" --link tests/ffi/entry.c
	if [ "$#" -eq 2 ]; then actual=$("$1" "$out"); else actual=$("$out"); fi
	test "$actual" = "$expected"
	rm "$out"
done
echo "Linked C and Parmanu entry points, argument validation, cleanup and output preservation passed"
