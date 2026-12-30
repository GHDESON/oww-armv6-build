#!/bin/sh
set -eu

USB_SUPPORT="${USB_SUPPORT:-no}"
case "$USB_SUPPORT" in
  yes|no) ;;
  *) echo "USB_SUPPORT must be yes or no" >&2; exit 2 ;;
esac

export CFLAGS="${CFLAGS:-} -O2 -march=armv6 -mfpu=vfp -mfloat-abi=hard"

if [ "$USB_SUPPORT" = "yes" ]; then
  apt-get -o Acquire::Check-Valid-Until=false update
  apt-get install -y --no-install-recommends libusb-dev
fi

WORKDIR=/tmp/oww-build
ARCHIVE=/input/oww-0.86.5.tar.gz
mkdir -p "$WORKDIR" /out
test -s "$ARCHIVE"
cd "$WORKDIR"

echo "Using supplied OWW 0.86.5 source archive:"
sha256sum "$ARCHIVE"
tar -tzf "$ARCHIVE" | head -n 5
tar -xzf "$ARCHIVE"

SRC_DIR="$(find . -mindepth 1 -maxdepth 1 -type d -name 'oww*' | head -n 1)"
if [ -z "$SRC_DIR" ]; then
  echo "Could not locate extracted OWW source directory." >&2
  exit 1
fi
cd "$SRC_DIR"

./configure --disable-gui
make -C src owwnogui

test -x src/owwnogui
cp src/owwnogui /out/owwnogui
strip /out/owwnogui

file /out/owwnogui | tee /out/file.txt
readelf -h /out/owwnogui > /out/elf-header.txt
readelf -A /out/owwnogui > /out/arm-attributes.txt
readelf --version-info /out/owwnogui > /out/symbol-versions.txt
objdump -p /out/owwnogui | grep NEEDED > /out/needed-libraries.txt || true
ldd /out/owwnogui | tee /out/linked-libraries.txt
if grep -q 'not found' /out/linked-libraries.txt; then
  echo "One or more runtime libraries are missing in the target build environment." >&2
  exit 1
fi

grep -q 'Tag_CPU_arch: v6' /out/arm-attributes.txt || {
  echo "Output does not advertise ARMv6 CPU attributes." >&2
  cat /out/arm-attributes.txt >&2
  exit 1
}
grep -q 'Tag_FP_arch: VFPv2' /out/arm-attributes.txt || {
  echo "Output does not advertise VFPv2." >&2
  cat /out/arm-attributes.txt >&2
  exit 1
}
grep -q 'Tag_ABI_VFP_args: VFP registers' /out/arm-attributes.txt || {
  echo "Output does not advertise hard-float VFP calling convention." >&2
  cat /out/arm-attributes.txt >&2
  exit 1
}

if [ "$USB_SUPPORT" = "yes" ]; then
  grep -q 'libusb-0.1.so.4' /out/needed-libraries.txt || {
    echo "USB selected, but libusb-0.1.so.4 is not linked." >&2
    exit 1
  }
else
  if grep -q 'libusb-0.1.so.4' /out/needed-libraries.txt; then
    echo "USB disabled, but libusb is still linked." >&2
    exit 1
  fi
fi

cat > /out/build-info.txt <<EOF
OWW version: 0.86.5
USB support selected: $USB_SUPPORT
Target: Raspbian Wheezy ARMv6 hard-float
Compiler: $(gcc --version | head -n 1)
CFLAGS: $CFLAGS
Configure: --disable-gui
EOF
echo "Build finished."
