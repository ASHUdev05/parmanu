#!/bin/sh
set -eu
root=$PWD
dir=$(mktemp -d)
. ./tools/linux-arch.sh
install -m 755 "target/linux-$arch/parmanu" "$dir/parmanu"
export LC_ALL=C
{
    cat native/lexer.pr
    for file in native/*.pr; do
        if [ "$file" != native/lexer.pr ]; then cat "$file"; fi
    done
} > "$dir/compiler.pr"
cmp "$dir/compiler.pr" "target/linux-$arch/compiler.pr"
cd "$dir"
run ./parmanu version
run ./parmanu build compiler.pr -o second
run ./second build compiler.pr -o third
cmp parmanu second
cmp second third
echo 'Native Linux fixed point verified'
for platform in windows-x64 linux-x64 linux-arm64; do
    run ./third build "$root/examples/ffi/math.pr" -o "$platform.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/imports.pr" -o "$platform-imports.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/mixed.pr" -o "$platform-mixed.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/stack.pr" -o "$platform-stack.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/loans.pr" -o "$platform-loans.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/buffers.pr" -o "$platform-buffers.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/slices.pr" -o "$platform-slices.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/records.pr" -o "$platform-records.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/values.pr" -o "$platform-values.o" --target "$platform-obj"
    run ./third build "$root/examples/ffi/results.pr" -o "$platform-results.o" --target "$platform-obj"
done
for invalid in "$root"/tests/ffi/reject-*.pr; do
    if run ./third build "$invalid" -o rejected.o --target "linux-$arch-obj"; then
        echo "Unexpected object for $invalid" >&2
        exit 1
    fi
    test ! -e rejected.o
done
if [ -z "${QEMU:-}" ] && command -v cc >/dev/null; then
    cc -Wall -Wextra -Werror "$root/tests/ffi/caller.c" "linux-$arch.o" -o caller
    ./caller
    cc -Wall -Wextra -Werror "$root/tests/ffi/imports.c" "linux-$arch-imports.o" -o imports
    ./imports
    cc -Wall -Wextra -Werror "$root/tests/ffi/mixed.c" "linux-$arch-mixed.o" -o mixed
    ./mixed
    cc -Wall -Wextra -Werror "$root/tests/ffi/stack.c" "linux-$arch-stack.o" -o stack
    ./stack
    cc -Wall -Wextra -Werror "$root/tests/ffi/loans.c" "linux-$arch-loans.o" -o loans
    ./loans
    cc -Wall -Wextra -Werror "$root/tests/ffi/buffers.c" "linux-$arch-buffers.o" -o buffers
    ./buffers
    cc -Wall -Wextra -Werror "$root/tests/ffi/slices.c" "linux-$arch-slices.o" -o slices
    ./slices
    cc -Wall -Wextra -Werror "$root/tests/ffi/records.c" "linux-$arch-records.o" -o records
    ./records
    cc -Wall -Wextra -Werror "$root/tests/ffi/values.c" "linux-$arch-values.o" -o values
    ./values
    cc -Wall -Wextra -Werror "$root/tests/ffi/results.c" "linux-$arch-results.o" -o results
    ./results
    (
        ulimit -c 0
        expected=132
        if [ "$arch" = arm64 ]; then expected=133; fi
        status=0
        ./records alias || status=$?
        test "$status" -eq "$expected"
        for fault in empty negative big wrap upper left right; do
            status=0
            ./slices "$fault" || status=$?
            test "$status" -eq "$expected"
        done
        for fault in negative upper left right; do
            status=0
            ./buffers "$fault" || status=$?
            test "$status" -eq "$expected"
        done
        for fault in null alias misaligned; do
            status=0
            ./loans "$fault" || status=$?
            test "$status" -eq "$expected"
        done
    )
    if cc "$root/tests/ffi/caller.c" "linux-$arch.o" "linux-$arch-imports.o" -o missing 2>missing.log; then
        echo 'Unexpected link without external C definitions' >&2
        exit 1
    fi
    grep -q combine_values missing.log
fi
run ./third doc "$root/examples/shop" --check | grep -q 'Checked 1 exported declarations'
run ./third doc "$root/tests/doc-example.pr" --check
run ./third doc "$root/tests/doc-example.pr" 'reference page.html'
grep -q 'Deprecated' 'reference page.html'
grep -q '&lt;script&gt;' 'reference page.html'
if run ./third doc "$root/tests/doc-example.pr" 'reference page.html'; then exit 1; fi
sed '/@return/d' "$root/tests/doc-example.pr" > bad-doc.pr
if run ./third doc bad-doc.pr --check > diagnostic 2>&1; then exit 1; fi
grep -q 'missing @return' diagnostic
echo 'Native ParmanuDoc passed'
mkdir project
(
    cd project
    for name in '../bad' 'a//b' 'a..b' 'bad name' 'org/vendor/lib' 'bad@tag'; do
        if run ../third init "$name" 2>error; then exit 1; fi
        test ! -e parmanu.mod
    done
    run ../third init github.com/example/संगणना
    printf 'module github.com/example/संगणना\n\nparmanu 0.1.0\n' > expected
    if run ../third init example.org/other 2>error; then exit 1; fi
    cmp expected parmanu.mod
    test ! -x parmanu.mod
    mkdir lib
    printf 'package lib\npub fn answer() -> int { 42 }\n' > lib/value.pr
    printf 'package main\nimport "github.com/example/संगणना/lib"\nfn main() { assert(lib.answer() == 42) }\n' > main.pr
    run ../third check .
    test "$(run ../third verify-lock .)" = '[]'
)
echo 'Native module creation, Unicode imports and overwrite protection passed'
cp -R "$root/tests/locks" locks
run ./third verify-lock locks > verified
cmp verified locks/parmanu.sum
reject_lock() {
    if run ./third verify-lock locks > verified 2>error; then exit 1; fi
    test ! -s verified
    grep -Fq 'parmanu.sum: error at byte' error
    grep -Fq "$1" error
}
sed 's/v1.2.3-beta/other/' "$root/tests/locks/parmanu.sum" > locks/parmanu.sum
reject_lock 'Locked version mismatch (line 10, column 16)'
sed 's/"digest"/"module"/' "$root/tests/locks/parmanu.sum" > locks/parmanu.sum
reject_lock 'unknown or duplicate lock field (line 5, column 15)'
printf '[]' > locks/parmanu.sum
reject_lock 'Missing lock entry'
echo 'Offline dependency metadata checks passed'
mkdir locks/vendor
net=locks/vendor/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
math=locks/vendor/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
cp "$root/tests/external/main.pr" locks
cp -R "$root/tests/external/net" "$net"
cp -R "$root/tests/external/math" "$math"
net_hash=$(run ./third digest "$net")
math_hash=$(run ./third digest "$math")
sed "s/F\{64\}/$net_hash/;s/1\{64\}/$math_hash/" "$root/tests/locks/parmanu.sum" > locks/parmanu.sum
run ./third build locks -o external-app
test "$(run ./external-app)" = '42'
run ./third test locks -o external-tests
test "$(run ./external-tests)" = 'external method'
printf '// changed\n' >> "$math/basic/math.pr"
if run ./third check locks 2>error; then exit 1; fi
grep -q 'Vendor checksum mismatch' error
echo 'Native offline transitive imports and tamper rejection passed'
mkdir snapshot
test "$(run ./third digest snapshot)" = E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
mkdir snapshot/sub
for n in 0 55 56 63 64 65 119 120 128; do
    head -c "$n" /dev/zero > "snapshot/sub/$n"
done
# Supplementary characters sort before U+F900 in UTF-16 ordinal order.
for name in 𐐀 豈 .hidden; do printf abc > "snapshot/$name"; done
printf '\000\377\200\015\012' > snapshot/bin
test "$(run ./third digest snapshot)" = E3E1A589973BAA16ACD42413DDF78496C1FCEE0513C49FE9CB89F2A0AE4A83B4
ln -s sub snapshot/link
if run ./third digest snapshot > verified 2>error; then exit 1; fi
test ! -s verified
echo 'Vendor digest, binary input, ordinal paths and link rejection passed'
printf 'fn main() {\n  let x=1\n}\n' > 'needs formatting.pr'
printf 'fn main() {\n\tlet x = 1\n}\n' > expected
if run ./third fmt 'needs formatting.pr' --check > output 2>error; then exit 1; fi
test ! -s output
grep -q 'source needs formatting' error
run ./third fmt 'needs formatting.pr' > formatted.pr
cmp expected formatted.pr
cat 'needs formatting.pr' | run ./third fmt - > output
cmp expected output
run ./third fmt - --check < formatted.pr
run ./third fmt - -o stdin.pr < 'needs formatting.pr'
cmp expected stdin.pr
run ./third fmt formatted.pr --check
run ./third fmt formatted.pr > output
cmp formatted.pr output
run ./third fmt 'needs formatting.pr' -o '新 copy.pr' > output
test ! -s output
cmp formatted.pr '新 copy.pr'
test ! -x '新 copy.pr'
if run ./third fmt formatted.pr -o 'needs formatting.pr' 2>error; then exit 1; fi
printf 'fn main() {\n  let x=1\n}\n' | cmp - 'needs formatting.pr'
printf 'fn broken() {' > broken.pr
if run ./third fmt broken.pr -o partial.pr 2>error; then exit 1; fi
test ! -e partial.pr
if run ./third fmt broken.pr > output 2>error; then exit 1; fi
test ! -s output
grep -q 'unclosed delimiter' error
cp 'needs formatting.pr' '新 source.pr'
chmod 444 '新 source.pr'
if run ./third fmt '新 source.pr' -w 2>error; then exit 1; fi
cmp 'needs formatting.pr' '新 source.pr'
chmod 640 '新 source.pr'
printf 'reserved' > '新 source.pr.tmp'
if run ./third fmt '新 source.pr' -w 2>error; then exit 1; fi
cmp 'needs formatting.pr' '新 source.pr'
printf 'reserved' | cmp - '新 source.pr.tmp'
mv '新 source.pr.tmp' reserved
ln -s '新 source.pr' link.pr
if run ./third fmt link.pr -w 2>error; then exit 1; fi
test -L link.pr
cmp 'needs formatting.pr' '新 source.pr'
run ./third fmt '新 source.pr' -w > output
test ! -s output
test ! -e '新 source.pr.tmp'
cmp formatted.pr '新 source.pr'
test "$(stat -c %a '新 source.pr')" = 640
inode=$(stat -c %i '新 source.pr')
run ./third fmt '新 source.pr' -w
test "$(stat -c %i '新 source.pr')" = "$inode"
if run ./third fmt - -w < formatted.pr 2>error; then exit 1; fi
if run ./third fmt broken.pr -w 2>error; then exit 1; fi
printf 'fn broken() {' | cmp - broken.pr
test ! -e broken.pr.tmp
mkdir -p 'sources/新 folder/sub' sources/empty sources/target sources/.git sources/vendor sources/tests/fail
cp 'needs formatting.pr' 'sources/新 folder/sub/first.pr'
cp 'needs formatting.pr' sources/second.pr
for name in target/a.pr .git/b.pr vendor/c.pr tests/fail/d.pr ignored.PR ignored.txt; do
    cp broken.pr "sources/$name"
done
ln -s .. sources/loop
ln -s ../broken.pr sources/link.pr
if run ./third fmt sources --check > output 2>error; then exit 1; fi
grep -Eq 'sources/.*\.pr: error at byte .*source needs formatting' error
test ! -s output
cmp 'needs formatting.pr' 'sources/新 folder/sub/first.pr'
cmp 'needs formatting.pr' sources/second.pr
run ./third fmt sources -w > output
test "$(wc -l < output)" -eq 2
grep -Fxq 'sources/新 folder/sub/first.pr' output
grep -Fxq 'sources/second.pr' output
cmp formatted.pr 'sources/新 folder/sub/first.pr'
cmp formatted.pr sources/second.pr
run ./third fmt sources --check
run ./third fmt sources/tests/ --check
if run ./third fmt sources -o directory-output.pr 2>error; then exit 1; fi
test ! -e directory-output.pr
run ./third fmt sources -w > output
test ! -s output
cp broken.pr sources/bad.pr
if run ./third fmt sources -w 2>error; then exit 1; fi
grep -q 'sources/bad.pr: error at byte .*unclosed delimiter' error
cmp broken.pr sources/bad.pr
mkdir batch
i=0
while test "$i" -lt 320; do
    printf 'fn f() {}' > "batch/entry-$i.pr"
    i=$((i+1))
done
run ./third fmt batch -w > output
test "$(wc -l < output)" -eq 320
run ./third fmt batch --check
mkdir -p '新 package/nested' empty-package
cp "$root/examples/answer/math.pr" '新 package/math.pr'
cp "$root/examples/answer/main.pr" '新 package/main.pr'
cp broken.pr '新 package/nested/ignored.pr'
cp broken.pr '新 package/ignored.txt'
ln -s ../broken.pr '新 package/link.pr'
run ./third check '新 package'
if run ./third run '新 package' --target linux-x64 2>error; then exit 1; fi
grep -q 'usage:' error
if run ./third run "$root/tests/type-error.pr" > output 2>error; then exit 1; fi
test ! -s output
grep -q 'type mismatch' error
if run ./third run '新 package' > output 2>error; then
    printf '42\n' | cmp - output
    run ./third run - < "$root/examples/hello.pr" > output
    printf 'Answer: 42\n' | cmp - output
    printf 'package main\nimport "std/io"\nfn main() { io.print(io.read()) }\n' > echo.pr
    run ./third run echo.pr < expected > output
    cmp expected output
    status=0
    run ./third run "$root/tests/trap/assert.pr" 2>error || status=$?
    test "$status" -eq 1
    grep -q 'assertion failed' error
    echo 'Native run, streams and child exit status passed'
else
    # User-mode QEMU alone cannot register a foreign ELF loader for execve.
    test -n "${QEMU:-}"
    "$QEMU" -strace ./third run '新 package' 2>trace && exit 1
    grep -Eq 'execve\(.*errno=8 ' trace
    grep -Eq 'unlinkat\(.*parmanu-run-.* = 0' trace
    echo 'Foreign child execution unavailable. Verified exec format error and cleanup.'
fi
ln -s "$root/examples/hello.pr" linked-source.pr
run ./third check linked-source.pr
run ./third build '新 package' -o answer
run ./answer > output
printf '42\n' | cmp - output
run ./third test '新 package' -o answer-test
run ./answer-test > output
printf 'cross-file call\n' | cmp - output
for platform in windows-x64 linux-x64 linux-arm64; do
    run ./third build "$root/examples/answer" -o "original-$platform" --target "$platform"
    run ./third build '新 package' -o "copy-$platform" --target "$platform"
    cmp "original-$platform" "copy-$platform"
done
if run ./third check empty-package 2>error; then exit 1; fi
grep -q 'directory contains no .pr files' error
printf 'package other\n' > '新 package/math.pr'
if run ./third build '新 package' -o bad-package 2>error; then exit 1; fi
test ! -e bad-package
grep -Fq 'math.pr: error at byte 8: expected package main (line 1, column 9)' error
printf 'package main\nfn double(int value) -> int { true }' > '新 package/math.pr'
if run ./third check '新 package' 2>error; then exit 1; fi
grep -q 'math.pr: error at byte .*type mismatch (line 2,' error
printf 'package main\nfn main() {}' > '新 package/math.pr'
if run ./third check '新 package' 2>error; then exit 1; fi
grep -Fq 'math.pr: error at byte 16: duplicate function (line 2, column 4)' error
printf 'package main\n// \200' > '新 package/math.pr'
if run ./third check '新 package' 2>error; then exit 1; fi
grep -Fq 'math.pr: error at byte 16: invalid UTF-8' error
printf '\357\273\277package main\nfn double(int value) -> int { value * 2 }' > '新 package/math.pr'
run ./third check '新 package'
printf 'package main\nfn before() -> int => double(3) // no final newline' > '新 package/first.pr'
run ./third check '新 package'
printf 'package main\nfn before() { ' > '新 package/first.pr'
if run ./third check '新 package' 2>error; then exit 1; fi
grep -q 'first.pr: error at byte .*unclosed block' error
echo 'Native multi-file packages and per-file diagnostics passed'
run ./third build "$root/examples/shop" -o shop
test "$(run ./shop)" = 42
mkdir -p module/lib module/数学 module/unrelated module/empty
printf 'module example.org/app\n\nparmanu 0.1.0\n' > module/parmanu.mod
printf 'broken' > module/unrelated/bad.pr
printf 'package main\nimport ("std/io" bills "example.org/app/lib")\nfn fee() -> int { 8 }\nfn main() { io.println(bills.total() + fee()) }\ntest "imported call" { assert(bills.total() == 34) }\n' > module/main.pr
printf 'package lib\nfn fee() -> int { 2 }\n' > module/lib/fee.pr
printf 'package lib\nimport "example.org/app/数学"\npub fn total() -> int { 数学.twice(16) + fee() }\n' > module/lib/sum.pr
printf 'package 数学\npub fn twice(int x) -> int { x * 2 }\n' > module/数学/math.pr
run ./third check module
run ./third build module -o local-app
test "$(run ./local-app)" = 42
run ./third test module -o local-tests
test "$(run ./local-tests)" = 'imported call'
reject_module() {
    if run ./third build module -o forbidden 2>error; then exit 1; fi
    test ! -e forbidden
    grep -Fq "$1" error
    grep -Fq "$2" error
}
printf 'package main\nimport "example.org/app/lib"\nfn f() -> int { lib.fee() }\n' > module/other.pr
reject_module 'other.pr: error at byte 62:' 'package function is private'
printf 'package main\nfn f() -> int { bills.total() }' > module/other.pr
reject_module 'other.pr:' 'unknown package qualifier'
printf 'package main\nimport "example.org/app/lib"\nimport "example.org/app/lib"' > module/other.pr
reject_module 'other.pr:' 'duplicate or reserved import name'
printf 'package main\nimport "example.org/app/empty"' > module/other.pr
reject_module 'other.pr: error at byte 20:' 'imported directory has no package sources'
printf 'package main\nimport "example.org/app/../lib"' > module/other.pr
reject_module 'other.pr:' 'invalid import path component'
printf 'package main\nimport "example.org/app2/lib"' > module/other.pr
reject_module 'other.pr:' 'expected a local subpackage'
printf 'package main\n' > module/other.pr
printf 'package 数学\nimport "example.org/app/lib"\npub fn twice(int x) -> int { x * 2 }' > module/数学/math.pr
reject_module 'math.pr:' 'package import cycle'
printf 'package wrong\n' > module/数学/math.pr
reject_module 'math.pr:' 'package name must match directory'
printf 'package 数学\npub fn twice(int x) -> int { fee() }' > module/数学/math.pr
reject_module 'math.pr:' 'unknown function'
echo 'Native local imports, private helpers, aliases and cycles passed'
cp -R "$root/examples/signals" signals
run ./third build signals -o signals-app
run ./signals-app > output
printf 'नमस्ते\nhello\ndone\n' | cmp - output
run ./third test signals -o signals-test
test "$(run ./signals-test)" = 'imported variant'
mkdir signals/second
printf 'package second\npub enum Signal { Stop }\n' > signals/second/signal.pr
printf 'package main\nimport "example.org/signals/second"\nfn wrong() -> string { describe(second.Stop) }\n' > signals/other.pr
if run ./third check signals 2>error; then exit 1; fi
grep -q 'other.pr: error at byte .*type mismatch' error
printf 'package second\nenum Signal { Stop }\n' > signals/second/signal.pr
if run ./third check signals 2>error; then exit 1; fi
grep -q 'other.pr: error at byte .*package enum is private' error
printf 'package main\nimport "example.org/signals/second"\nfn hidden(second.Signal x) {}\n' > signals/other.pr
if run ./third check signals 2>error; then exit 1; fi
grep -q 'other.pr: error at byte .*package enum is private' error
printf 'pub fn expose() -> Signal { Stop }\n' >> signals/second/signal.pr
if run ./third check signals 2>error; then exit 1; fi
grep -q 'second/signal.pr: error at byte .*package enum is private' error
printf 'package main\nimport "example.org/signals/wire"\nfn incomplete(wire.Signal s) -> string { switch s { case wire.Stop: "done" } }\n' > signals/other.pr
if run ./third check signals 2>error; then exit 1; fi
grep -q 'other.pr: error at byte .*non-exhaustive switch' error
echo 'Imported enum identity, privacy and exhaustiveness passed'
cp -R "$root/examples/accounts" accounts
run ./third build accounts -o accounts-app
test "$(run ./accounts-app)" = '42'
cat > accounts/bank/other.pr <<'EOF'
package bank
class Hidden {}
pub class Key { fn init() {} }
pub struct Locked { int code }
pub fn open() -> Locked { return Locked(5) }
EOF
reject_account_access() {
	printf 'package main\nimport "example.org/accounts/bank"\nfn leak() { %s }\n' "$1" > accounts/other.pr
	if run ./third check accounts 2>error; then exit 1; fi
	grep -q "other.pr: error at byte .*: $2 (line 3, column " error
}
reject_account_access 'let a = bank.Account(5) let n = a.balance' 'private field'
reject_account_access 'let a = bank.Locked(5)' 'constructor requires public fields'
reject_account_access 'let a = bank.Hidden()' 'package type is private'
reject_account_access 'let a = bank.Key()' 'package constructor is private'
reject_account_access 'let a = bank.Account(5) let n = a.secret()' 'package method is private'
reject_account_access 'Optional<bank.Account> a = None let n = a?.secret()' 'package method is private'
reject_account_access 'let a = bank.open() let n = a.code' 'package field is private'
echo 'Imported class and struct access passed'
printf 'package contracts\ninterface Internal {}\npub struct Amount {}\n' > accounts/contracts/extra.pr
reject_contract() {
	printf 'package main\nimport c "example.org/accounts/contracts"\n%s\n' "$1" > accounts/other.pr
	if run ./third check accounts 2>error; then exit 1; fi
	grep -q "other.pr: error at byte .*: $2 (line 3, column " error
}
reject_contract 'class Wrong implements c.Balance { pub fn available() -> bool { true } }' 'unsatisfied interface'
reject_contract 'class Hidden implements c.Balance { fn available() -> int { 1 } }' 'unsatisfied interface'
reject_contract 'class Hidden { fn available() -> int { 1 } } fn leak() { let x = Hidden() let n = c.read(x) }' 'object type mismatch'
reject_contract 'fn leak(&dyn c.Internal x) {}' 'package type is private'
reject_contract 'fn leak(&dyn c.Amount x) {}' 'expected interface'
echo 'Imported interface visibility and conformance passed'
cp -R "$root/examples/meters" meters
run ./third build meters -o meters-app
test "$(run ./meters-app)" = "$(printf '40\n42')"
cp "$root/tests/inheritance/bases.pr" meters/units/bases.pr
while IFS='|' read -r source diagnostic column; do
	printf 'package main\nimport u "example.org/meters/units"\n%s\n' "$source" > meters/other.pr
	if run ./third check meters 2>error; then exit 1; fi
	grep -Fq "other.pr: error at byte " error
	grep -Fq ": $diagnostic (line 3, column $column)" error
done < "$root/tests/inheritance/rejections.txt"
echo 'Imported base fields, visibility and virtual dispatch passed'
cp "$root/examples/unit.pr" ./-unit.pr
run ./third check -unit.pr < /dev/null
cp ./-unit.pr ./-
run ./third check ./- < /dev/null
run ./third check - < ./-unit.pr
run ./third test - -o stdin-tests < ./-unit.pr
run ./stdin-tests
cat compiler.pr | run ./third build - -o piped
cmp third piped
printf 'नमस्ते 🌍' > 'नमस्ते 🌍.txt'
: > empty.txt
printf '\300\257' > bad.txt
truncate -s 1048577 large.txt
truncate -s 1048576 exact.txt
run ./third build "$root/tests/read_text.pr" -o read-text
run ./read-text > output
printf 'missing\nनमस्ते 🌍\n' > expected
cmp expected output
printf 'é\000🌍' > expected
cmp expected '新 🌍.txt'
test -f zero.txt && test ! -s zero.txt || exit 1
test ! -e nul-path
echo 'Checked UTF-8 file creation and reads passed'
for target in windows-x64 linux-x64 linux-arm64; do
    case "$target" in
        windows-x64) expected="$root/target/parmanu.exe" ;;
        *) expected="$root/target/$target/parmanu" ;;
    esac
    run ./third build "$root/target/compiler.pr" -o "$target" --target "$target"
    cmp "$target" "$expected"
    run ./third test "$root/examples/unit.pr" -o "test-$target" --target "$target"
done
if run ./third build "$root/examples/hello.pr" -o bad --target linux-unknown 2>error; then exit 1; fi
grep -q 'expected windows-x64' error
test ! -e bad
echo 'All three target compilers reproduced byte for byte'
for src in "$root"/examples/*.pr; do
    name=$(basename "$src" .pr)
    run ./third check "$src"
    run ./third build "$src" -o "$name"
    run "./$name" > output
    diff -u "$root/tests/$name.txt" output
    echo "Passed $name"
done
for src in "$root"/tests/fail/*.pr "$root/tests/type-error.pr"; do
    if run ./third check "$src" 2>error; then echo "Accepted $src" >&2; exit 1; fi
    grep -Eq '^error at byte [0-9]+: .*[(]line [0-9]+, column [0-9]+[)]' error
done
for src in "$root"/tests/trap/*.pr; do
    name=$(basename "$src" .pr)
    run ./third build "$src" -o "trap-$name"
    status=0
    run "./trap-$name" 2>error || status=$?
    test "$status" = 1
    grep -Eq 'runtime error|assertion failed' error
done
printf 'package main\n// \300\257' > invalid.pr
if run ./third build - -o invalid-output < invalid.pr 2>error; then exit 1; fi
test ! -e invalid-output
grep -q 'UTF-8' error
if run ./third fmt invalid.pr > output 2>error; then exit 1; fi
test ! -s output
grep -q 'invalid UTF-8' error
if run ./third check invalid.pr 2>error; then exit 1; fi
grep -q 'invalid UTF-8' error
run ./third test "$root/examples/unit.pr" -o 'unit tests'
run ./'unit tests'
run ./third < "$root/examples/hello.pr" > filtered
cmp hello filtered
if run ./third build "$root/examples/hello.pr" -o second 2>error; then exit 1; fi
cmp parmanu second
echo 'Linux diagnostics, traps, test harness, streams and overwrite protection passed'
