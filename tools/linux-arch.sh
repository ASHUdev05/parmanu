# Shared by the native Linux test and packaging scripts from the checkout root.
arch=${1:-x64}
case "$arch" in
    x64) machine=x86_64 ;;
    arm64) machine=aarch64 ;;
    *) echo 'Expected x64 or arm64' >&2; exit 1 ;;
esac
pkg="parmanu-0.1.0-dev.2-linux-$machine.tar.gz"
if [ -n "${QEMU:-}" ]; then
    runner=$(command -v "$QEMU")
    QEMU=$(realpath "$runner")
fi
run() {
    if [ -n "${QEMU:-}" ]; then "$QEMU" "$@"; else "$@"; fi
}
