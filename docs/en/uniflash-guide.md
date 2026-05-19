# UniFlash Guide

This guide describes the safe programming order for the CC1352R layout used by
Rehydrator.

## Main Rule

Do not use full chip erase. Preserve the BIM + CCFG sector unless you
intentionally reprogram it.

TI UniFlash:

```text
https://www.ti.com/tool/UNIFLASH
```

## Required HEX Files

| File | Source | Note |
| --- | --- | --- |
| `bim/bim_onchip.hex` | Reference BIM artifact | Contains BIM and CCFG for the last flash sector. |
| `bim/bim_onchip-trace.hex` | Trace BIM artifact | Optional BIM variant for serial boot-decision logs. |
| `upload/old-firmware.hex` | `make upload-files` | Persistent fallback firmware image. |
| `upload/new-firmware.hex` | `make upload-files` | Valid user/update firmware image. |
| `upload/new-firmware-broken.hex` | `make new-firmware-broken-upload-files` | Invalid IMGID image for fallback testing. |

## Programming Order

```text
1. BIM             -> 0x00056000 - 0x00057FFF
2. old-firmware    -> 0x00030000 - 0x00051FFF
3. Reset           -> old-firmware runs
4. new-firmware    -> 0x00000000 - 0x0002FFFF
5. Reset           -> new-firmware runs
```

## HEX vs BIN

HEX files include address records, so UniFlash can place them without a manual
base address. BIN files are raw and must be programmed with an explicit base:

```text
upload/old-firmware.bin -> 0x00030000
upload/new-firmware.bin -> 0x00000000
```

Use `.hex` files for normal flashing because they reduce the chance of entering
the wrong start address.

## Step-by-Step

1. Build upload files:

```sh
make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files
```

2. Connect the board over USB/debugger.

3. Open UniFlash and select `CC1352R1F3`. If the onboard debugger is visible,
   select `XDS110`.

4. Disable mass erase or full flash erase.

5. Program BIM:

```text
bim/bim_onchip.hex
```

6. Program the persistent fallback image:

```text
upload/old-firmware.hex
```

7. Reset and confirm that the old firmware runs.

```text
[OLD-FW] heartbeat
```

8. Program the valid user/update image:

```text
upload/new-firmware.hex
```

9. Reset and confirm that the new firmware runs.

```text
[NEW-FW] heartbeat
```

## Broken Image Test

To validate fallback behavior:

```text
1. Program bim/bim_onchip-trace.hex if serial BIM logs are needed.
2. Program upload/old-firmware.hex into the persistent fallback slot.
3. Program upload/new-firmware-broken.hex into the user slot.
4. Reset the board.
```

Expected result: BIM rejects the invalid user image and starts
`old-firmware`.
