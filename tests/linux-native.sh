#!/bin/sh
set -eu
dir=$(mktemp -d)
install -m 755 target/linux-x64/parmanu "$dir/parmanu"
cd "$dir"
./parmanu version
./parmanu build "$OLDPWD/target/linux-x64/compiler.pr" -o second
./second build "$OLDPWD/target/linux-x64/compiler.pr" -o third
cmp parmanu second
cmp second third
echo 'Native Linux fixed point verified'
root=$OLDPWD
for src in "$root"/examples/*.pr; do
    name=$(basename "$src" .pr)
    ./third check "$src"
    ./third build "$src" -o "$name"
    "./$name" > output
    diff -u "$root/tests/$name.txt" output
    echo "Passed $name"
done
for src in "$root"/tests/fail/*.pr "$root/tests/type-error.pr"; do
    if ./third check "$src" 2>error; then echo "Accepted $src" >&2; exit 1; fi
    grep -q '^error at byte ' error
done
for src in "$root"/tests/trap/*.pr; do
    name=$(basename "$src" .pr)
    ./third build "$src" -o "trap-$name"
    status=0
    "./trap-$name" 2>error || status=$?
    test "$status" = 1
    grep -Eq 'runtime error|assertion failed' error
done
printf 'package main\n// \300\257' > invalid.pr
if ./third check invalid.pr 2>error; then exit 1; fi
grep -q 'invalid UTF-8' error
./third test "$root/examples/unit.pr" -o 'unit tests'
./'unit tests'
./third < "$root/examples/hello.pr" > filtered
cmp hello filtered
if ./third build "$root/examples/hello.pr" -o second 2>error; then exit 1; fi
cmp parmanu second
echo 'Linux diagnostics, traps, test harness, streams and overwrite protection passed'
