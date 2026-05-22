# BIM On-Chip Notes

Rehydrator does not replace TI BIM. It adapts Contiki-NG firmware images to the
flash layout expected by an on-chip BIM build.

## Reference Artifacts

| File | Role |
| --- | --- |
| `bim/bim_onchip.hex` | Reference BIM HEX image for the BIM + CCFG sector. |
| `bim/bim_onchip-trace.hex` | Trace-enabled BIM image for observing image-selection decisions over serial. |
| `../bim_onchip/Debug_unsecure/bim_onchip.map` | Local TI BIM build map used to confirm BIM, CCFG, entry point, and symbol addresses. |
| `../bim_onchip/bim_cc26x2_cc13x2.cmd` | TI BIM linker script that explains why BIM and CCFG occupy the last flash page. |

The `Debug_unsecure` BIM configuration is sufficient for this experiment. It
does not require secure signing, so the debug OAD header fields `crc32`, `len`,
`imgEndAddr`, and segment lengths can remain `0xFFFFFFFF`.

## Trace BIM

Trace BIM uses the same flash region as the normal BIM image:

```text
0x00056000 - 0x00057FFF
```

Use it when you need serial logs explaining why a candidate image was accepted
or rejected. In the broken IMGID test, `new-firmware-broken` must not run; BIM
should reject it and start `old-firmware`.

## Only BIM Programmed

If only `bim/bim_onchip-trace.hex` is programmed and both firmware slots are
empty, BIM still boots but cannot find a valid OAD image. This experiment proves
that BIM scans flash page starts and performs an IMGID check for each candidate.

Full example log:

```text
docs/report/outputs/bim-only-trace.txt
```

Short excerpt:

```text
[BIM] boot
[BIM] scan page=0x00 type=0x07 addr=0x00000000
[BIM] reject page=0x00 reason=IMGID hex=FF FF FF FF FF FF FF FF
...
[BIM] scan page=0x18 type=0x00 addr=0x00030000
[BIM] reject page=0x18 reason=IMGID hex=FF FF FF FF FF FF FF FF
...
[BIM] scan page=0x2B type=0x00 addr=0x00056000
[BIM] reject page=0x2B reason=IMGID hex=00 40 01 20 31 68 05 00
[BIM] no valid image found
```

`FF FF FF FF FF FF FF FF` means the scanned flash page is erased. At
`0x00056000`, BIM is reading its own vector table bytes as if they were an OAD
header; those bytes do not match the `CC13x2R1` IMGID, so the candidate is
rejected. The result confirms that BIM and CCFG are present, but no runnable
firmware image exists.

## Fallback With Empty User Slot

If `bim/bim_onchip-trace.hex` and `old-firmware.hex` are programmed while the
user slot is empty, BIM rejects the erased user pages first. At page `0x18`
(`0x00030000`), it finds the persistent fallback header, accepts the `imgID`,
`imgType`, and entry fields, then jumps to `0x00030100`.

Full example log:

```text
docs/report/outputs/bim-old-fallback-trace.txt
```

Short excerpt:

```text
[BIM] scan page=0x00 type=0x07 addr=0x00000000
[BIM] reject page=0x00 reason=IMGID hex=FF FF FF FF FF FF FF FF
...
[BIM] scan page=0x18 type=0x00 addr=0x00030000
[BIM] header page=0x18 imgID='CC13x2R1' type=0x00 entry=0x00030100
[BIM] jump page=0x18 entry=0x00030100
[INFO: persist-fw] [OLD-FW] fallback image awake, version=0x00010000
[INFO: persist-fw] [OLD-FW] heartbeat 1; waiting in fallback mode
```

This log proves that an empty user/update slot does not break the device when a
valid persistent fallback image exists. The periodic `[ERR : Stack] Check
failed` line is emitted by Contiki's stack checker; the continuing heartbeat
logs show that the fallback firmware remains alive.

## Valid User Firmware Selection

When `new-firmware.hex` is programmed at page `0x00`, BIM finds a valid
`CC13x2R1` IMGID and `APPSTACKLIB` (`type=0x07`) header in the first candidate.
It then jumps directly to the user entry address `0x00000100` without needing
the persistent fallback slot.

Full example log:

```text
docs/report/outputs/bim-new-firmware-trace.txt
```

Short excerpt:

```text
[BIM] scan page=0x00 type=0x07 addr=0x00000000
[BIM] header page=0x00 imgID='CC13x2R1' type=0x07 entry=0x00000100
[BIM] jump page=0x00 entry=0x00000100
[INFO: new-fw    ] [NEW-FW] update image is live, version=0x00020000
[INFO: new-fw    ] [NEW-FW] heartbeat 1; upgraded firmware is running
```

This log shows that BIM prioritizes the user slot when the update image is
valid, and that the upgraded firmware is actually running.

## Fallback After Broken IMGID

When `new-firmware-broken.hex` is programmed in the user slot, page `0x00`
contains an OAD header, but its `imgID` field is deliberately set to `BAD-IMG!`.
BIM rejects that image, continues scanning the remaining user-slot page starts,
and eventually jumps to the valid `old-firmware` fallback image at page `0x18`.

Full example log:

```text
docs/report/outputs/bim-broken-imgid-fallback-trace.txt
```

Short excerpt:

```text
[BIM] scan page=0x00 type=0x07 addr=0x00000000
[BIM] reject page=0x00 reason=IMGID got='BAD-IMG!' hex=42 41 44 2D 49 4D 47 21
...
[BIM] scan page=0x18 type=0x00 addr=0x00030000
[BIM] header page=0x18 imgID='CC13x2R1' type=0x00 entry=0x00030100
[BIM] jump page=0x18 entry=0x00030100
[INFO: persist-fw] [OLD-FW] fallback image awake, version=0x00010000
```

This log proves that the broken update image is rejected before its application
code can run, and the system continues from the safe fallback firmware.

## Verified BIM Placement

The local BIM map used for this project showed:

| Symbol / region | Address or range |
| --- | ---: |
| BIM entry point | `ResetISR = 0x0005653D` |
| Vector table | `g_pfnVectors = 0x00056000` |
| `.resetVecs` | `0x00056000 - 0x000560D7` |
| `.text` | `0x000560D8 - 0x0005656B` |
| `OAD_IMG_ID` | `0x0005656C` |
| `.ccfg` / `__ccfg` | `0x00057FA8 - 0x00057FFF` |

These addresses directly drive the Rehydrator layout:

1. Application firmware must not overlap `0x00056000 - 0x00057FFF`.
2. `new-firmware` starts at `0x00000000` and enters at `0x00000100`.
3. `old-firmware` starts at `0x00030000` and enters at `0x00030100`.
4. Application images discard `.ccfg`; CCFG is supplied by BIM.
