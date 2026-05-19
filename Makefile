CONTIKI_PROJECT = old-firmware new-firmware new-firmware-broken
PROJECTDIRS += src include
CFLAGS += -DPROJECT_CONF_PATH=\"project-conf.h\"

FIRMWARE_GOALS = $(filter old-firmware new-firmware new-firmware-broken,$(MAKECMDGOALS))

ifneq ($(filter old-firmware,$(FIRMWARE_GOALS)),)
PROJECT_SOURCEFILES += oad_hdr_old.c
endif

ifneq ($(filter new-firmware,$(FIRMWARE_GOALS)),)
PROJECT_SOURCEFILES += oad_hdr.c
endif

ifneq ($(filter new-firmware-broken,$(FIRMWARE_GOALS)),)
PROJECT_SOURCEFILES += oad_hdr_broken.c
endif

ifneq ($(words $(FIRMWARE_GOALS)),1)
ifneq ($(FIRMWARE_GOALS),)
$(error Build only one firmware image at a time)
endif
endif

all:
	@echo "Build one OAD image at a time:"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/old-firmware.ld old-firmware"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware-broken"
	@echo "Create device upload files:"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 new-firmware-broken-upload-files"
	@echo "  make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-manifest"
	@false

DEBUG = 1
TARGET ?= simplelink
BOARD ?= sensortag/cc1352r1
CONTIKI ?= ../..
OBJCOPY ?= arm-none-eabi-objcopy
MKDIR_P ?= mkdir -p
UPLOAD_DIR ?= upload

UPLOAD_BUILD_ROOT = build/$(TARGET)/$(BOARD)

.PHONY: upload-files new-firmware-upload-files old-firmware-upload-files new-firmware-broken-upload-files upload-manifest
.NOTPARALLEL: upload-files

upload-files: old-firmware-upload-files new-firmware-upload-files
	$(MAKE) TARGET=$(TARGET) BOARD=$(BOARD) UPLOAD_DIR=$(UPLOAD_DIR) upload-manifest

new-firmware-upload-files:
	$(MAKE) TARGET=$(TARGET) BOARD=$(BOARD) LDSCRIPT=linker/new-firmware.ld new-firmware
	$(MKDIR_P) $(UPLOAD_DIR)
	@elf="$$(find "$(UPLOAD_BUILD_ROOT)" -type f -name "new-firmware.$(TARGET)" | head -n 1)"; \
	if [ -z "$$elf" ]; then \
	  echo "Could not find new-firmware.$(TARGET) under $(UPLOAD_BUILD_ROOT)"; \
	  exit 1; \
	fi; \
	echo "Using $$elf"; \
	$(OBJCOPY) -O ihex "$$elf" "$(UPLOAD_DIR)/new-firmware.hex"; \
	$(OBJCOPY) -O binary --gap-fill 0xFF "$$elf" "$(UPLOAD_DIR)/new-firmware.bin"; \
	echo "Created $(UPLOAD_DIR)/new-firmware.hex and $(UPLOAD_DIR)/new-firmware.bin"

new-firmware-broken-upload-files:
	$(MAKE) TARGET=$(TARGET) BOARD=$(BOARD) LDSCRIPT=linker/new-firmware.ld new-firmware-broken
	$(MKDIR_P) $(UPLOAD_DIR)
	@elf="$$(find "$(UPLOAD_BUILD_ROOT)" -type f -name "new-firmware-broken.$(TARGET)" | head -n 1)"; \
	if [ -z "$$elf" ]; then \
	  echo "Could not find new-firmware-broken.$(TARGET) under $(UPLOAD_BUILD_ROOT)"; \
	  exit 1; \
	fi; \
	echo "Using $$elf"; \
	$(OBJCOPY) -O ihex "$$elf" "$(UPLOAD_DIR)/new-firmware-broken.hex"; \
	$(OBJCOPY) -O binary --gap-fill 0xFF "$$elf" "$(UPLOAD_DIR)/new-firmware-broken.bin"; \
	echo "Created $(UPLOAD_DIR)/new-firmware-broken.hex and $(UPLOAD_DIR)/new-firmware-broken.bin"
	$(MAKE) TARGET=$(TARGET) BOARD=$(BOARD) UPLOAD_DIR=$(UPLOAD_DIR) upload-manifest

old-firmware-upload-files:
	$(MAKE) TARGET=$(TARGET) BOARD=$(BOARD) LDSCRIPT=linker/old-firmware.ld old-firmware
	$(MKDIR_P) $(UPLOAD_DIR)
	@elf="$$(find "$(UPLOAD_BUILD_ROOT)" -type f -name "old-firmware.$(TARGET)" | head -n 1)"; \
	if [ -z "$$elf" ]; then \
	  echo "Could not find old-firmware.$(TARGET) under $(UPLOAD_BUILD_ROOT)"; \
	  exit 1; \
	fi; \
	echo "Using $$elf"; \
	$(OBJCOPY) -O ihex "$$elf" "$(UPLOAD_DIR)/old-firmware.hex"; \
	$(OBJCOPY) -O binary --gap-fill 0xFF "$$elf" "$(UPLOAD_DIR)/old-firmware.bin"; \
	echo "Created $(UPLOAD_DIR)/old-firmware.hex and $(UPLOAD_DIR)/old-firmware.bin"

upload-manifest:
	$(MKDIR_P) $(UPLOAD_DIR)
	@manifest="$(UPLOAD_DIR)/manifest.txt"; \
	{ \
	  echo "Rehydrator upload manifest"; \
	  echo "Generated UTC: $$(date -u +%Y-%m-%dT%H:%M:%SZ)"; \
	  echo "Git commit: $$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"; \
	  echo "Target: $(TARGET)"; \
	  echo "Board: $(BOARD)"; \
	  echo; \
	  printf "%s\t%s\t%s\t%s\t%s\t%s\n" "file" "sha256" "flash_start" "slot" "firmware_version" "role"; \
	  for image in old-firmware new-firmware new-firmware-broken; do \
	    case "$$image" in \
	      old-firmware) start="0x00030000"; slot="persistent"; version="0x00010000"; role="fallback image";; \
	      new-firmware) start="0x00000000"; slot="user"; version="0x00020000"; role="valid update image";; \
	      new-firmware-broken) start="0x00000000"; slot="user"; version="0xBAADF00D"; role="invalid IMGID test image";; \
	    esac; \
	    for ext in hex bin; do \
	      file="$(UPLOAD_DIR)/$$image.$$ext"; \
	      if [ -f "$$file" ]; then \
	        hash="$$(sha256sum "$$file" | awk '{print $$1}')"; \
	        printf "%s\t%s\t%s\t%s\t%s\t%s\n" "$$image.$$ext" "$$hash" "$$start" "$$slot" "$$version" "$$role"; \
	      fi; \
	    done; \
	  done; \
	} > "$$manifest"; \
	echo "Created $$manifest"

# Contiki-NG uses a global LDSCRIPT variable, so build the two OAD images
# separately. Each linker script reserves 0x100 bytes for the TI OAD header
# and places reset vectors at the prgEntry address used by the BIM header.
#
# make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/old-firmware.ld old-firmware
# make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware
# make TARGET=simplelink BOARD=sensortag/cc1352r1 LDSCRIPT=linker/new-firmware.ld new-firmware-broken
# make TARGET=simplelink BOARD=sensortag/cc1352r1 upload-files
# make TARGET=simplelink BOARD=sensortag/cc1352r1 new-firmware-broken-upload-files
include $(CONTIKI)/Makefile.include
