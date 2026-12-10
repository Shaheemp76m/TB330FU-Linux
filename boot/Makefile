CROSS_COMPILE ?= aarch64-linux-gnu-
CC := $(CROSS_COMPILE)gcc
CFLAGS := -static -Os -Wall -Wextra -Werror -std=c11 -D_POSIX_C_SOURCE=200809L
BUILD_DIR ?= ../build/boot

.PHONY: all clean

all: $(BUILD_DIR)/init

$(BUILD_DIR)/init: init.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f $(BUILD_DIR)/init
