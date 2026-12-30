# OWW 0.86.5 – Raspberry Pi ARMv6 build

**Original project:** [One-wire weather – OWW](https://oww.sourceforge.net/)

This repository is an independent legacy build setup; it is not the original
OWW project and is not an official upstream release. It builds the historical **OWW 0.86.5** source as `owwnogui`
for the BCM2708 / ARM1176 generation: 32-bit ARMv6, VFPv2, hard-float ABI,
and a Raspbian Wheezy-compatible userspace.

The build runs on GitHub-hosted runners. The Raspberry Pi is not used as a
build machine.

## Run a build

1. Open **Actions**.
2. Select **Build OWW 0.86.5 for Raspberry Pi ARMv6**.
3. Click **Run workflow**.
4. Choose `usb_support`:
   - `no`: build without libusb support.
   - `yes`: install libusb-0.1 development files for the DS9490R path.
5. Download the artifact from the completed workflow run.

The artifact includes `owwnogui` and reports for the ELF header, program
headers, ARM attributes, required symbol versions, dynamic dependencies,
resolved target libraries, and build setup.

## Why Raspbian, not Debian armhf?

The original Pi is ARMv6. Debian Wheezy's official `armhf` binaries target
ARMv7 and are not suitable for this processor. Raspbian's Wheezy armhf port
was specifically compiled for ARMv6 plus VFP and the hard-float ABI.

The container uses a historical Raspbian Wheezy ARM hard-float root filesystem
under QEMU. The build sets `-march=armv6 -mfpu=vfp -mfloat-abi=hard`
explicitly. This is intended to match the CPU/ABI facts collected from the
target Pi; the produced binary still requires a runtime test on the device.

## Source

The workflow downloads the unmodified `oww-0.86.5.tar.gz` archive from the
original SourceForge download URL supplied for this project. It verifies the
archive against the pinned SHA-256 checksum
`d374cfb421b8a421acd3d049b3ec6113e25ebfdf31a973143ee05ac69a8a30d6`
before compiling. The source version is fixed at 0.86.5.

## Validation and limitations

The workflow checks that the output advertises ARMv6 and the hard-float VFP
calling convention, verifies the ARM hard-float dynamic loader, checks that
all ELF `DT_NEEDED` libraries resolve in the target root filesystem, and
verifies the GLIBC symbol-version requirement is no newer than GLIBC 2.13.
It also verifies the presence or absence of the legacy
`libusb-0.1.so.4` dependency according to the selected option. Finally,
the workflow runs the target ARM dynamic loader and performs a bounded
`owwnogui` startup smoke test inside the ARMv6 container under QEMU. The
smoke test catches loader failures and fatal execution signals; it does not
emulate a DS9490R or prove that sensor readings work.

The dependency check deliberately uses ELF metadata plus the target
root filesystem's library cache rather than `ldd`. Running `ldd` on an ARM
binary under QEMU user emulation on an x86 runner can misleadingly report
"not a dynamic executable"; that message is not a reliable diagnosis here.

A successful compile and static ABI checks are not proof of runtime
compatibility or device functionality. Test the executable on the actual
Raspberry Pi before replacing the existing binary.

See [the comparison report](reports/build-comparison.md) for the comparison
with the supplied historical reference binaries.

Raspbian Wheezy and its package repositories are end-of-life. The container
is for reproducible legacy builds only, not for internet-facing services.
