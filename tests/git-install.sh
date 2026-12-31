#!/bin/sh
# Use only local Git repositories. The ARM suite can call the host's Git
# even on machines without foreign executable registration.
set -eu
root=$PWD
. ./tools/linux-arch.sh
tmp=$(mktemp -d)
install -m 755 "target/linux-$arch/parmanu" "$tmp/parmanu"
cd "$tmp"
mkdir app
commit_library() {
    git -C "$1" init -q
    git -C "$1" add .
    git -C "$1" -c user.name=Test -c user.email=test@example.invalid -c commit.gpgSign=false commit -qm fixture
    git -C "$1" -c user.name=Test -c user.email=test@example.invalid -c tag.gpgSign=false tag -a v1 -m release
}
cp -R "$root/tests/external/net" 'first library'
cp -R "$root/tests/external/math" 'second library'
commit_library 'first library'
commit_library 'second library'
cd app
cp "$root/tests/external/main.pr" .
run ../parmanu init example.org/shop
# Exercise the default HTTPS URL without a network request.
export GIT_ALLOW_PROTOCOL=file
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$tmp/first library.insteadOf"
export GIT_CONFIG_VALUE_0=https://example.org/net.git
run ../parmanu get example.org/net@v1
second=$(git -C '../second library' rev-parse HEAD)
run ../parmanu get "example.org/数学@$second" '../second library'
run ../parmanu check .
cp parmanu.mod expected.mod
cp parmanu.sum expected.sum
run ../parmanu get example.org/net@v1 '../first library'
run ../parmanu get "example.org/数学@$second" '../second library'
cmp parmanu.mod expected.mod
cmp parmanu.sum expected.sum
if run ../parmanu get example.org/net@missing '../first library' 2>error; then exit 1; fi
if run ../parmanu get example.org/wrong@v1 '../first library' 2>error; then exit 1; fi
if run ../parmanu get example.org/shop@v1 '../first library' 2>error; then exit 1; fi
grep -q 'local module path' error
cp -R "$root/tests/external/net" ../unsafe
ln -s ../outside ../unsafe/linked.pr
commit_library ../unsafe
if run ../parmanu get example.org/net@v1 ../unsafe 2>error; then exit 1; fi
grep -q 'cannot install Git snapshot' error
cp -R "$root/tests/external/net" ../oversize
head -c 1048576 /dev/zero > ../oversize/large.pr
commit_library ../oversize
if run ../parmanu get example.org/net@v1 ../oversize 2>error; then exit 1; fi
grep -q 'archive size' error
cmp parmanu.mod expected.mod
cmp parmanu.sum expected.sum
test -z "$(find vendor -name '.get-*' -print)"
printf '// new revision\n' >> '../first library/answer.pr'
git -C '../first library' -c user.name=Test -c user.email=test@example.invalid -c commit.gpgSign=false commit -qam update
git -C '../first library' -c tag.gpgSign=false tag v2
run ../parmanu get example.org/net@v2 '../first library'
test "$(grep -c '^require example.org/net ' parmanu.mod)" = 1
grep -q '^require example.org/net v2$' parmanu.mod
run ../parmanu build . -o offline
test "$(run ./offline)" = '42'
printf '// tampered\n' >> "vendor/$second/basic/math.pr"
if run ../parmanu check . 2>error; then exit 1; fi
grep -q 'Vendor checksum mismatch' error
echo 'Native Git installation, update, rollback and offline builds passed'
