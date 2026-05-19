# Build and Verification

This document collects the build commands, upload artifact generation, and
layout verification flow.

## Build Commands

Contiki-NG uses a global `LDSCRIPT` value, so each image is built separately.

Persistent fallback image:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/old-firmware.ld old-firmware
```

Valid user/update image:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware
```

Broken IMGID fallback-test image:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware-broken
```

If this project is not placed relative to a Contiki-NG tree as expected by the
default `CONTIKI ?= ../..` setting, pass the path explicitly:

```sh
make CONTIKI=/path/to/contiki-ng TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files
```

## Upload Files

Create the HEX/BIN files used by UniFlash:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files
```

The target builds `old-firmware` and `new-firmware`, converts each ELF file to
Intel HEX and raw BIN, then writes the files into `upload/`.

Create the invalid IMGID test image:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 new-firmware-broken-upload-files
```

Generated files:

| File | Meaning | BIN base address |
| --- | --- | ---: |
| `upload/old-firmware.hex` | Persistent fallback image with OAD header | Address stored in HEX |
| `upload/old-firmware.bin` | Raw persistent fallback binary | `0x00030000` |
| `upload/new-firmware.hex` | Valid user image with OAD header | Address stored in HEX |
| `upload/new-firmware.bin` | Raw valid user binary | `0x00000000` |
| `upload/new-firmware-broken.hex` | Invalid IMGID user image | Address stored in HEX |
| `upload/new-firmware-broken.bin` | Raw invalid IMGID user binary | `0x00000000` |
| `upload/manifest.txt` | SHA256, slot, version, and role metadata | Not programmed |

## Manifest Check

`upload/manifest.txt` is tab-separated and records the generated artifact name,
SHA256 digest, flash start address, slot, firmware version, and role.

Example checksum verification:

```sh
awk -F '\t' 'NR > 7 { print $2 "  upload/" $1 }' upload/manifest.txt | sha256sum -c -
```

## Layout Verification

Run the verification helper after building upload files:

```sh
scripts/verify-layout.sh
```

The script checks:

- `.image_header` placement
- `.resetVecs` placement
- slot boundaries
- OAD `IMGID`
- image type
- program entry address
- software version
- the intentionally invalid `BAD-IMG!` broken-image case

## CI

Repository checks keep generated firmware outputs out of git, lint Markdown,
run a lightweight C syntax check, and validate helper script syntax. The
firmware build workflow uses the Contiki-NG container to build upload files,
verify the layout, and upload firmware artifacts for each CI run.
