# Glossary

## Platform

| Term | Meaning |
| --- | --- |
| Rehydrator | Project name for a CC1352R firmware layout experiment with fallback behavior. |
| CC1352R | TI SimpleLink microcontroller targeted by this project. |
| CC1352R1F3 | Device variant selected in CCS/UniFlash. |
| SensorTag / `sensortag/cc1352r1` | Contiki-NG board value used by the build commands. |
| Contiki-NG | Embedded operating system used to build the firmware images. |
| SimpleLink | TI platform family and Contiki-NG `TARGET` value. |

## Boot and OAD

| Term | Meaning |
| --- | --- |
| BIM | Boot Image Manager. TI boot component that finds and jumps to a valid OAD image. |
| OAD | Over-the-Air Download. TI firmware update and image-selection model. |
| On-chip OAD | OAD layout where multiple firmware images live in the same device flash. |
| CCFG | Customer Configuration. Critical flash configuration that affects reset and boot behavior. |
| Bootloader | Code that runs before the application firmware. Rehydrator uses TI BIM instead of writing a new bootloader. |
| Secure OAD | Production flow with stronger CRC/signature/image-tool processing. Not implemented here. |

## Images and Slots

| Term | Meaning |
| --- | --- |
| Firmware image | Executable application image programmed into device flash. |
| `old-firmware` | Persistent fallback firmware image. |
| `new-firmware` | Valid user/update firmware image. |
| `new-firmware-broken` | Invalid IMGID image used to confirm fallback behavior. |
| User image | Primary image checked first by BIM. |
| Persistent fallback | Image used when the primary user image is missing or invalid. |
| Slot | Flash address range reserved for one firmware image. |
| `APPSTACKLIB` | OAD image type used by the user/update image. |
| `PERSISTENT_APP` | OAD image type used by the fallback image. |

## Addresses and Sections

| Term | Meaning |
| --- | --- |
| Header | OAD metadata block at the beginning of each image slot. |
| Entry / `prgEntry` | Program address BIM jumps to after accepting an image. |
| Reset vector | CPU vector table placed after the OAD header in this layout. |
| `.image_header` | Linker section containing the OAD image header object. |
| `.resetVecs` | Linker section containing reset vectors. |
| `.ccfg` | Device configuration section. Application images discard it; BIM supplies CCFG. |
| ELF | Linked firmware output used for inspection. |
| HEX | Intel HEX output with embedded addresses, preferred for UniFlash. |
| BIN | Raw binary output that requires a manual base address. |
