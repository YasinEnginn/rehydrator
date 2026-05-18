#!/usr/bin/env sh
set -eu

TARGET="${TARGET:-simplelink}"
BOARD="${BOARD:-sensortag/cc1352r1}"
BUILD_ROOT="${BUILD_ROOT:-build/$TARGET/$BOARD}"
READELF="${READELF:-arm-none-eabi-readelf}"
OBJCOPY="${OBJCOPY:-arm-none-eabi-objcopy}"
OBJDUMP="${OBJDUMP:-arm-none-eabi-objdump}"

TMP_WORK="$(mktemp -d "${TMPDIR:-/tmp}/verify-layout.XXXXXX")"
trap 'rm -rf "$TMP_WORK"' EXIT

find_elf() {
  image="$1"
  if [ ! -d "$BUILD_ROOT" ]; then
    return 0
  fi
  find "$BUILD_ROOT" -type f -name "$image.$TARGET" | head -n 1
}

normalize_u32() {
  printf "0x%08X" "$(($1))"
}

normalize_u16() {
  printf "0x%04X" "$(($1))"
}

normalize_u8() {
  printf "0x%02X" "$(($1))"
}

section_field() {
  elf="$1"
  section="$2"
  offset="$3"
  "$READELF" -SW "$elf" | awk -v section="$section" -v offset="$offset" '
    {
      for(i = 1; i <= NF; i++) {
        if($i == section) {
          print "0x" $(i + offset)
          exit
        }
      }
    }'
}

section_addr() {
  section_field "$1" "$2" 2
}

section_size() {
  section_field "$1" "$2" 4
}

check_section() {
  image="$1"
  elf="$2"
  section="$3"
  expected="$4"
  actual="$(section_addr "$elf" "$section")"

  if [ -z "$actual" ]; then
    echo "$image $section expected $expected, got missing" >&2
    exit 1
  fi

  actual="$(normalize_u32 "$actual")"
  expected="$(normalize_u32 "$expected")"

  if [ "$actual" != "$expected" ]; then
    echo "$image $section expected $expected, got $actual" >&2
    exit 1
  fi

  echo "$image $section = $actual"
}

check_section_max_size() {
  image="$1"
  elf="$2"
  section="$3"
  max_size="$4"
  actual="$(section_size "$elf" "$section")"

  if [ -z "$actual" ]; then
    echo "$image $section size expected <= $max_size, got missing" >&2
    exit 1
  fi

  actual_dec="$(($actual))"
  max_dec="$(($max_size))"

  if [ "$actual_dec" -gt "$max_dec" ]; then
    echo "$image $section size expected <= $(normalize_u32 "$max_size"), got $(normalize_u32 "$actual_dec")" >&2
    exit 1
  fi

  echo "$image $section size = $(normalize_u32 "$actual_dec")"
}

check_slot_bounds() {
  image="$1"
  elf="$2"
  slot_base="$3"
  slot_size="$4"
  slot_base_dec="$(($slot_base))"
  slot_limit_dec="$((slot_base_dec + $slot_size))"
  max_end_dec="$slot_base_dec"
  section_list="$TMP_WORK/$image.sections"

  "$OBJDUMP" -h "$elf" | awk '
    NF >= 7 && $1 ~ /^[0-9]+$/ {
      section = $2
      size = $3
      lma = $5
      next
    }
    section != "" {
      if($0 ~ /ALLOC/) {
        print section, size, lma
      }
      section = ""
    }' > "$section_list"

  while read -r section size_hex lma_hex; do
    [ -n "$section" ] || continue
    size_dec="$((0x$size_hex))"
    lma_dec="$((0x$lma_hex))"

    if [ "$size_dec" -eq 0 ]; then
      continue
    fi

    if [ "$lma_dec" -ge "$slot_base_dec" ] && [ "$lma_dec" -lt "$slot_limit_dec" ]; then
      end_dec="$((lma_dec + size_dec))"
      if [ "$end_dec" -gt "$slot_limit_dec" ]; then
        echo "$image $section exceeds slot: end $(normalize_u32 "$end_dec"), limit $(normalize_u32 "$slot_limit_dec")" >&2
        exit 1
      fi
      if [ "$end_dec" -gt "$max_end_dec" ]; then
        max_end_dec="$end_dec"
      fi
    fi
  done < "$section_list"

  echo "$image flash load end <= $(normalize_u32 "$max_end_dec") within $(normalize_u32 "$slot_base_dec")-$(normalize_u32 "$slot_limit_dec")"
}

extract_header() {
  image="$1"
  elf="$2"
  header_bin="$TMP_WORK/$image.image_header.bin"
  "$OBJCOPY" -O binary --only-section=.image_header "$elf" "$header_bin"
  printf "%s" "$header_bin"
}

check_bytes() {
  image="$1"
  file="$2"
  field="$3"
  offset="$4"
  length="$5"
  expected="$6"
  actual="$(od -An -v -j "$offset" -N "$length" -tx1 "$file" | tr -d ' \n')"

  if [ "$actual" != "$expected" ]; then
    echo "$image header $field expected $expected, got ${actual:-missing}" >&2
    exit 1
  fi

  echo "$image header $field = $actual"
}

check_u8() {
  image="$1"
  file="$2"
  field="$3"
  offset="$4"
  expected="$5"
  actual_dec="$(od -An -j "$offset" -N 1 -tu1 "$file" | awk '{ print $1 }')"
  actual="$(normalize_u8 "$actual_dec")"
  expected="$(normalize_u8 "$expected")"

  if [ "$actual" != "$expected" ]; then
    echo "$image header $field expected $expected, got ${actual:-missing}" >&2
    exit 1
  fi

  echo "$image header $field = $actual"
}

check_u16() {
  image="$1"
  file="$2"
  field="$3"
  offset="$4"
  expected="$5"
  actual_dec="$(od -An -j "$offset" -N 2 -tu2 "$file" | awk '{ print $1 }')"
  actual="$(normalize_u16 "$actual_dec")"
  expected="$(normalize_u16 "$expected")"

  if [ "$actual" != "$expected" ]; then
    echo "$image header $field expected $expected, got ${actual:-missing}" >&2
    exit 1
  fi

  echo "$image header $field = $actual"
}

check_u32() {
  image="$1"
  file="$2"
  field="$3"
  offset="$4"
  expected="$5"
  actual_dec="$(od -An -j "$offset" -N 4 -tu4 "$file" | awk '{ print $1 }')"
  actual="$(normalize_u32 "$actual_dec")"
  expected="$(normalize_u32 "$expected")"

  if [ "$actual" != "$expected" ]; then
    echo "$image header $field expected $expected, got ${actual:-missing}" >&2
    exit 1
  fi

  echo "$image header $field = $actual"
}

check_image() {
  image="$1"
  elf="$2"
  header_addr="$3"
  entry_addr="$4"
  slot_base="$5"
  slot_size="$6"
  expected_img_id="$7"
  expected_img_type="$8"
  expected_soft_ver="$9"

  check_section "$image" "$elf" .image_header "$header_addr"
  check_section "$image" "$elf" .resetVecs "$entry_addr"
  check_section_max_size "$image" "$elf" .image_header 0x00000100
  check_slot_bounds "$image" "$elf" "$slot_base" "$slot_size"

  header_bin="$(extract_header "$image" "$elf")"
  check_bytes "$image" "$header_bin" imgID 0 8 "$expected_img_id"
  check_u8 "$image" "$header_bin" imgType 18 "$expected_img_type"
  check_u32 "$image" "$header_bin" prgEntry 28 "$entry_addr"
  check_bytes "$image" "$header_bin" softVer 32 4 "$expected_soft_ver"
  check_u16 "$image" "$header_bin" hdrLen 40 0x0038
  check_u32 "$image" "$header_bin" startAddr 52 "$slot_base"
}

old_elf="$(find_elf old-firmware)"
new_elf="$(find_elf new-firmware)"
broken_elf="$(find_elf new-firmware-broken)"

if [ -z "$old_elf" ] || [ -z "$new_elf" ]; then
  echo "Could not find both firmware ELF files under $BUILD_ROOT" >&2
  echo "Run: make TARGET=$TARGET BOARD=$BOARD upload-files" >&2
  exit 1
fi

check_image old-firmware "$old_elf" \
  0x00030000 0x00030100 0x00030000 0x00022000 \
  4343313378325231 0x00 00000100

check_image new-firmware "$new_elf" \
  0x00000000 0x00000100 0x00000000 0x00030000 \
  4343313378325231 0x07 00000200

if [ -n "$broken_elf" ]; then
  check_image new-firmware-broken "$broken_elf" \
    0x00000000 0x00000100 0x00000000 0x00030000 \
    4241442d494d4721 0x07 baadf00d
else
  echo "new-firmware-broken not found; build it to verify the invalid IMGID fallback test image"
  if [ "${REQUIRE_BROKEN:-0}" = "1" ]; then
    exit 1
  fi
fi
