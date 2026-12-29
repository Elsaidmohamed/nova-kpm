TARGET_COMPILE ?= aarch64-linux-gnu-
CC := $(TARGET_COMPILE)gcc

ifndef KP_DIR
ifneq ($(MAKECMDGOALS),clean)
$(error KP_DIR must point to the official bmax121/KernelPatch checkout)
endif
endif

LD := $(TARGET_COMPILE)ld
CFLAGS += -nostdinc -fno-pic -fno-PIC -fno-pie -fno-stack-protector
CFLAGS += -fno-asynchronous-unwind-tables -fno-unwind-tables -fno-exceptions
INCLUDE_DIRS := kernel/include kernel/patch/include kernel/linux/include kernel/linux/arch/arm64/include kernel/linux/tools/arch/arm64/include
INCLUDE_FLAGS := $(foreach dir,$(INCLUDE_DIRS),-I$(KP_DIR)/$(dir))

all: kpm_preview.kpm

kpm_preview.o: kpm_preview.c
	$(CC) $(CFLAGS) $(INCLUDE_FLAGS) -c -O2 -o $@ $<

kpm_preview.kpm: kpm_preview.o
	$(CC) -r -o $@ $^

clean:
	rm -f kpm_preview.o kpm_preview.kpm

.PHONY: all clean
