# Binary comparison: historical references and GitHub Actions builds

## Scope

This report compares the three supplied reference executables with the two
executables produced by GitHub Actions on 2026-12-30. It is a static ELF
comparison; it does not prove that the new executables behave identically at
runtime.

## Summary

| File | Role | Size (bytes) | USB dependency | ARM ABI |
|---|---|---:|---|---|
| Supplied `owwnogui` | Historical reference, no USB | 593,984 | absent | ARMv6 / VFPv2 / hard-float |
| Supplied `owwnogui(1)` | Historical reference, USB | 650,199 | present | ARMv6 / VFPv2 / hard-float |
| Supplied `owwnogui(2)` | Currently running Pi binary | 651,099 | present | ARMv6 / VFPv2 / hard-float |
| Actions `usb_support=no` | New no-USB build | 189,420 | absent | ARMv6 / VFPv2 / hard-float |
| Actions `usb_support=yes` | New USB build | 201,068 | present | ARMv6 / VFPv2 / hard-float |

The new executables were stripped. The supplied reference files contain
debug information and are not stripped. Their file sizes therefore should
not be compared as if they measured equivalent payloads. The size reduction
is expected from removing debug sections; it does not by itself establish
functional equivalence.

## Architecture and ABI

All five files were inspected as ELF32 little-endian ARM EABI5 executables.
The ARM attributes in the two new files and the three supplied references
report:

- CPU architecture: ARMv6
- Floating-point architecture: VFPv2
- VFP argument convention: VFP registers (hard-float)

The new files also declare the ARM hard-float interpreter
`/lib/ld-linux-armhf.so.3`, matching the interpreter reported by the
supplied reference files.

## Dynamic dependencies

The new no-USB build has the same direct dependency names as the historical
no-USB reference:

- `libm.so.6`
- `libcurl.so.4`
- `libgcc_s.so.1`
- `libc.so.6`

The new USB build has the same direct dependency names as the historical
USB reference and the currently running Pi binary:

- `libm.so.6`
- `libusb-0.1.so.4`
- `libcurl.so.4`
- `libgcc_s.so.1`
- `libc.so.6`

This confirms that the workflow's USB selection changes the expected direct
libusb dependency, and that the newly built USB binary's dependency shape
matches the supplied USB references.

## Symbol-version requirements

The inspected reference and new executables require GLIBC symbols no newer
than `GLIBC_2.7`. The new executables also record the legacy curl symbol
version `CURL_OPENSSL_3` and GCC runtime symbol version `GCC_3.5`.
The supplied Pi reports GLIBC 2.13, so the recorded GLIBC symbol requirement
is not newer than the target's installed GLIBC version.

This does not independently verify every transitive library version or
runtime behavior. The target's installed curl, OpenSSL, libusb, and other
runtime libraries still need to be present and compatible.

## SHA-256

| File | SHA-256 |
|---|---|
| Historical no-USB reference | `23564d38f3dce7f969ab2cf29b5d725fbcf75cfebd0fff5a52b92163eca0c89e` |
| Historical USB reference | `7bbdb8867cba9c0c2a204e7664c776644e34e70e434ee4838912df7e289233b1` |
| Currently running Pi binary | `cef3f0408fc7d5c38c8682dbca5e8551b768102a2ea7cdde6a77b34376ff1d4f` |
| New Actions no-USB build | `0138e88f7be35b1405d1c3fb312efbf3a5dc5a82cc8f58d1d87450075c995632` |
| New Actions USB build | `d71b3417dba9e4c38fa26dfed5b979c5dce2e8ad7b73fcfc2f420be1f4fb1e9d` |

## Conclusion and remaining validation

The static evidence is encouraging: both new builds target the same ARMv6
hard-float ABI as the supplied files, use the expected dynamic loader, have
GLIBC requirements within the Pi's reported GLIBC 2.13, and have the expected
USB/no-USB direct dependency sets.

The new files are not byte-for-byte replacements for the references. This is
expected because they were freshly compiled and stripped. Static inspection
cannot prove that all OWW features behave identically. Final confirmation
requires testing on the Raspberry Pi, especially a DS9490R test with the USB
build. Keep the currently working executable as a backup until those tests
pass.
