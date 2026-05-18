#include <stdint.h>

#include "oad_image_header.h"
#include "oad_layout.h"

#define BROKEN_OAD_IMG_ID {'B', 'A', 'D', '-', 'I', 'M', 'G', '!'}

/*
 * Deliberately invalid user image header for fallback testing.
 * BIM should reject this image before jumping to the application code.
 */
const imgHdr_t _imgHdr __attribute__((section(".image_header"), used)) = {
    .fixedHdr = {
        .imgID      = BROKEN_OAD_IMG_ID,
        .crc32      = DEFAULT_CRC,
        .bimVer     = BIM_VER,
        .metaVer    = META_VER,
        .techType   = OAD_WIRELESS_TECH_PROPRF,
        .imgCpStat  = DEFAULT_STATE,
        .crcStat    = DEFAULT_STATE,
        .imgType    = OAD_IMG_TYPE_APPSTACKLIB,
        .imgNo      = 0x0,
        .imgVld     = INVALID_ADDR,
        .len        = INVALID_LEN,
        .prgEntry   = OAD_USER_ENTRY,
        .softVer    = {0xBA, 0xAD, 0xF0, 0x0D},
        .imgEndAddr = INVALID_ADDR,
        .hdrLen     = OAD_IMG_FULL_HDR_LEN,
        .rfu        = 0xFFFF,
    },
    .imgPayload = {
        .segTypeImg   = IMG_PAYLOAD_SEG_ID,
        .wirelessTech = OAD_WIRELESS_TECH_PROPRF,
        .rfu          = DEFAULT_STATE,
        .imgSegLen    = INVALID_LEN,
        .startAddr    = OAD_USER_IMAGE_BASE,
    }
};
