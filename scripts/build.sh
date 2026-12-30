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
readelf -l /out/owwnogui > /out/program-headers.txt
readelf -A /out/owwnogui > /out/arm-attributes.txt
readelf --version-info /out/owwnogui > /out/symbol-versions.txt
readelf -d /out/owwnogui > /out/dynamic-section.txt
readelf -d /out/owwnogui |
  sed -n 's/.*Shared library: \[\(.*\)\].*/\1/p' > /out/needed-libraries.txt

# ldd is unreliable when an ARM executable is inspected through QEMU user
# emulation on an x86 GitHub runner. Resolve DT_NEEDED entries against the
# target rootfs library cache instead.
: > /out/linked-libraries.txt
while IFS= read -r library; do
  [ -n "$library" ] || continue
  resolved="$(ldconfig -p 2>/dev/null |
    awk -v wanted="$library" '$1 == wanted { sub(/^.*=> /, ""); print; exit }')"
  if [ -z "$resolved" ] || [ ! -e "$resolved" ]; then
    echo "Required target library is not available: $library" >&2
    exit 1
  fi
  printf '%s => %s\n' "$library" "$resolved" | tee -a /out/linked-libraries.txt
done < /out/needed-libraries.txt

INTERPRETER="$(sed -n 's/.*Requesting program interpreter: \(.*\)]/\1/p' /out/program-headers.txt | head -n 1)"
if [ -z "$INTERPRETER" ] || [ ! -e "$INTERPRETER" ]; then
  echo "ARM hard-float dynamic loader is missing: ${INTERPRETER:-not declared}" >&2
  exit 1
fi
printf '%s\n' "$INTERPRETER" > /out/interpreter.txt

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
case "$INTERPRETER" in
  /lib/ld-linux-armhf.so.3) ;;
  *) echo "Unexpected ARM interpreter: $INTERPRETER" >&2; exit 1 ;;
esac

MAX_GLIBC="$(grep -oE 'GLIBC_[0-9]+(\.[0-9]+)*' /out/symbol-versions.txt | sort -Vu | tail -n 1 || true)"
if [ -z "$MAX_GLIBC" ] ||
   [ "$(printf '%s\n' "$MAX_GLIBC" GLIBC_2.13 | sort -V | tail -n 1)" != "GLIBC_2.13" ]; then
  echo "GLIBC requirement is newer than the target's GLIBC 2.13: ${MAX_GLIBC:-not detected}" >&2
  exit 1
fi

if [ "$USB_SUPPORT" = "yes" ]; then
  grep -qx 'libusb-0.1.so.4' /out/needed-libraries.txt || {
    echo "USB selected, but libusb-0.1.so.4 is not linked." >&2
    exit 1
  }
else
  if grep -qx 'libusb-0.1.so.4' /out/needed-libraries.txt; then
    echo "USB disabled, but libusb is still linked." >&2
    exit 1
  fi
fi

# Run the ARM dynamic loader and the program itself inside the ARMv6
# container. GitHub's binfmt/QEMU setup emulates these ARM processes on x86.
echo "Running ARM dynamic-loader smoke test under QEMU..."
"$INTERPRETER" --list /out/owwnogui > /out/qemu-loader-test.txt 2>&1
cat /out/qemu-loader-test.txt

echo "Running bounded owwnogui startup smoke test under QEMU..."
set +e
timeout 8s /out/owwnogui </dev/null > /out/qemu-startup-test.txt 2>&1
STARTUP_STATUS=$?
set -e
cat /out/qemu-startup-test.txt
case "$STARTUP_STATUS" in
  0|1|2|3|4|5|6|7|8|9|10|11|12|13|14|15|16|17|18|19|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62|63|64|65|66|67|68|69|70|71|72|73|74|75|76|77|78|79|80|81|82|83|84|85|86|87|88|89|90|91|92|93|94|95|96|97|98|99|100|101|102|103|104|105|106|107|108|109|110|111|112|113|114|115|116|117|118|119|120|121|122|123|124) ;;
  *) echo "QEMU startup smoke test failed with status $STARTUP_STATUS." >&2; exit 1 ;;
esac
if grep -Eqi 'error while loading shared libraries|cannot execute binary file|illegal instruction|segmentation fault' /out/qemu-startup-test.txt; then
  echo "QEMU startup output contains a loader or fatal execution error." >&2
  exit 1
fi
printf 'QEMU startup smoke test status: %s (0-124 accepted; 124 means the process remained running until the 8-second timeout).\\n' "$STARTUP_STATUS" > /out/qemu-smoke-test.txt

cat > /out/build-info.txt <<EOF
OWW version: 0.86.5
USB support selected: $USB_SUPPORT
Target: Raspbian Wheezy ARMv6 hard-float
Compiler: $(gcc --version | head -n 1)
CFLAGS: $CFLAGS
Configure: --disable-gui
Dynamic loader: $INTERPRETER
Maximum GLIBC requirement: $MAX_GLIBC
Runtime dependency check: all DT_NEEDED libraries resolved in target rootfs
EOF
echo "Build finished."
