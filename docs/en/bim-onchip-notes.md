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
