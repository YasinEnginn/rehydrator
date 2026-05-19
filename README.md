# Rehydrator

**CC1352R firmware fallback and OAD layout reference for Contiki-NG and TI BIM.**

Rehydrator demonstrates how to place two Contiki-NG firmware images into a
CC1352R flash layout compatible with TI BIM/OAD:

- a persistent fallback image
- a user/update image
- a broken image scenario for fallback validation
- linker-script based slot placement
- ELF/header verification tooling
- UniFlash flashing guide

| Feature | Status |
| --- | --- |
| Target MCU | TI CC1352R |
| Board | LPSTK/SensorTag CC1352R1 |
| OS | Contiki-NG |
| Boot flow | TI BIM / OAD |
| Fallback image | Supported |
| Broken image test | Supported |
| Secure OAD signing | Not implemented |

## Quick Start

Build the persistent fallback image and the valid user/update image:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files
```

Generated upload artifacts:

```text
upload/old-firmware.hex
upload/new-firmware.hex
upload/old-firmware.bin
upload/new-firmware.bin
upload/manifest.txt
```

Build the intentionally broken user image used to validate fallback behavior:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 new-firmware-broken-upload-files
```

Verify the generated ELF layout and OAD image headers:

```sh
scripts/verify-layout.sh
```

Use `.hex` files with UniFlash when possible. Intel HEX carries flash addresses
inside the file, so `old-firmware` and `new-firmware` are placed into the
expected slots without manually entering a base address.

## ⚠️ Flashing Safety

Do not erase sector `43` unless you intentionally reprogram BIM + CCFG.

- Sector `0-23`: user/update firmware
- Sector `24-40`: persistent fallback firmware
- Sector `41`: update metadata
- Sector `42`: recovery/staging area
- Sector `43`: BIM + CCFG, critical boot area

Avoid full chip erase during firmware experiments. A full erase can remove BIM
or CCFG and leave the board outside the expected boot flow.

## Flash Map

```text
0x00000000 +----------------------+
           | User / Update Image  | pages 0 - 23
0x00030000 +----------------------+
           | Persistent Fallback  | pages 24 - 40
0x00052000 +----------------------+
           | Metadata             | page 41
0x00054000 +----------------------+
           | Recovery             | page 42
0x00056000 +----------------------+
           | BIM + CCFG           | page 43
0x00058000 +----------------------+
```

| Page / sector | Address range | Region | Firmware role |
| ---: | ---: | --- | --- |
| `0-23` | `0x00000000 - 0x0002FFFF` | User image slot | `new-firmware`, `new-firmware-broken` |
| `24-40` | `0x00030000 - 0x00051FFF` | Persistent fallback slot | `old-firmware` |
| `41` | `0x00052000 - 0x00053FFF` | Metadata | Reserved |
| `42` | `0x00054000 - 0x00055FFF` | Recovery | Reserved |
| `43` | `0x00056000 - 0x00057FFF` | BIM + CCFG | TI BIM boot area |

## Boot Flow

```mermaid
flowchart TD
    A[Reset] --> B[ROM boot and CCFG settings]
    B --> C[TI BIM at 0x00056000]
    C --> D{Valid APPSTACKLIB at page 0?}
    D -- Yes --> E[new-firmware entry 0x00000100]
    D -- No --> F{Valid persistent fallback?}
    F -- Yes --> G[old-firmware entry 0x00030100]
    F -- No --> H[Boot failure or recovery path]
```

The existing BIM is not rewritten by this repository. The firmware linker
scripts and OAD headers are adapted to the flash layout expected by TI BIM.

## Test Scenarios

| Scenario | Flash state | Expected log | Expected result |
| --- | --- | --- | --- |
| Fallback only | BIM + `old-firmware`, empty user slot | `[OLD-FW] heartbeat` | BIM starts the persistent fallback image |
| Valid update | BIM + `old-firmware` + `new-firmware` | `[NEW-FW] heartbeat` | BIM prefers the page 0 user image |
| Broken IMGID | BIM + `old-firmware` + `new-firmware-broken` | `[OLD-FW] heartbeat` | BIM rejects the invalid user image and keeps fallback |
| Trace BIM | `bim/bim_onchip-trace.hex` + old + broken | BIM reject logs and `[OLD-FW] heartbeat` | The rejection reason is visible over serial |
| Wrong erase | Sector `43` or `24-40` erased accidentally | Logs may disappear | BIM/CCFG or fallback image must be restored |

## Who Is This For?

This project is useful for:

- students learning embedded bootloaders and firmware update flows
- developers experimenting with TI CC1352R OAD/BIM layouts
- engineers who want a minimal fallback firmware example
- researchers testing safe firmware replacement behavior on constrained IoT nodes

## Repository Map

Application sources, OAD header sources, public headers, linker scripts,
documentation, and third-party binary artifacts are grouped into dedicated
directories while the top-level `Makefile` remains the build entry point.

| Path | Purpose |
| --- | --- |
| `src/old-firmware.c` | Persistent fallback application with green LED heartbeat |
| `src/new-firmware.c` | Valid user/update application with red LED heartbeat |
| `src/new-firmware-broken.c` | Invalid IMGID scenario for fallback validation |
| `src/oad_hdr.c` | OAD header for the valid user image |
| `src/oad_hdr_old.c` | OAD header for the persistent fallback image |
| `src/oad_hdr_broken.c` | OAD header with intentionally invalid `BAD-IMG!` ID |
| `include/oad_image_header.h` | Packed TI OAD image header definitions |
| `include/oad_layout.h` | Central flash slot, entry point, and version constants |
| `include/project-conf.h` | Project-level Contiki-NG configuration |
| `linker/old-firmware.ld` | Linker script for the persistent fallback slot |
| `linker/new-firmware.ld` | Linker script for the page 0 user slot |
| `Makefile` | Contiki-NG build targets and upload artifact generation |
| `scripts/verify-layout.sh` | ELF section, OAD header, and slot-boundary checks |
| `bim/` | Reference BIM HEX artifacts and redistribution notice |
| `docs/en/` | English technical documentation |
| `docs/tr/` | Turkish technical documentation and coursework notes |

## Documentation

| Topic | English | Turkish |
| --- | --- | --- |
| Flash layout | [docs/en/flash-layout.md](docs/en/flash-layout.md) | [docs/tr/flash-layout.md](docs/tr/flash-layout.md) |
| Build and verification | [docs/en/build-and-verification.md](docs/en/build-and-verification.md) | [docs/tr/build-and-verification.md](docs/tr/build-and-verification.md) |
| UniFlash guide | [docs/en/uniflash-guide.md](docs/en/uniflash-guide.md) | [docs/tr/uniflash-guide.md](docs/tr/uniflash-guide.md) |
| Glossary | [docs/en/glossary.md](docs/en/glossary.md) | [docs/tr/glossary.md](docs/tr/glossary.md) |
| BIM notes | [docs/en/bim-onchip-notes.md](docs/en/bim-onchip-notes.md) | [docs/tr/bim-onchip-notes.md](docs/tr/bim-onchip-notes.md) |

The original Turkish report remains under [docs/report/](docs/report/).

## Firmware Artifacts

Generated firmware files are not committed to the repository. Use `upload/` for
local test builds and GitHub Releases for distributable artifacts.

A release bundle should contain:

```text
old-firmware.hex
new-firmware.hex
new-firmware-broken.hex
old-firmware.bin
new-firmware.bin
new-firmware-broken.bin
manifest.txt
sha256sums.txt
flash-layout.md
```

The release workflow packages validated upload files on version tags and adds
checksums beside the firmware artifacts.

## BIM Binary Notice

`bim/bim_onchip.hex` and `bim/bim_onchip-trace.hex` are reference BIM flashing
artifacts. They are kept separate from the MIT-licensed project source. Before
redistributing these files, verify the licensing terms of the corresponding TI
SimpleLink SDK/BIM source.

## Scope

Implemented:

- page 0 user/update firmware slot
- persistent fallback firmware slot at `0x00030000`
- BIM/OAD-compatible image headers
- linker-script based slot placement
- generated `.hex` / `.bin` upload files
- manifest with SHA256, slot, version, and role metadata
- layout verification script
- broken IMGID scenario for fallback testing

Out of scope:

- rewriting TI BIM
- implementing a new bootloader
- production secure OAD signing
- automatic CRC/signature packaging with TI OAD Image Tool

## Academic Context

This project was originally developed as part of a BIL304 operating systems
course assignment. It has been structured as a reusable reference project for
CC1352R firmware layout, fallback testing, and BIM/OAD experiments.
