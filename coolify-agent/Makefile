CC ?= cc
PYTHON ?= python3

CFLAGS ?= -std=c99 -Wall -Wextra -Werror -O2
FREESTANDING_CFLAGS ?= -std=c99 -Wall -Wextra -Werror -Os -ffreestanding -fno-builtin
INCLUDES := -Iinclude -Isrc
BUILD_DIR := build

PROTOCOL_SRCS := \
	src/string.c \
	src/protocol/crc32c.c \
	src/protocol/frame.c \
	src/protocol/handshake.c \
	src/protocol/message.c \
	src/protocol/stream.c

.PHONY: all agent fixtures fuzz-corpus test fuzz-smoke clean

all: test

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

agent: $(BUILD_DIR)
ifeq ($(shell uname -s),Linux)
	$(CC) $(FREESTANDING_CFLAGS) $(INCLUDES) -nostdlib -static src/main.c $(PROTOCOL_SRCS) -o $(BUILD_DIR)/coolify-agent
	test "$$(wc -c < $(BUILD_DIR)/coolify-agent)" -lt 512000
else
	$(CC) $(FREESTANDING_CFLAGS) $(INCLUDES) -c src/main.c -o $(BUILD_DIR)/main.o
endif

fixtures:
	$(PYTHON) tools/generate_hex_fixtures.py

fuzz-corpus: fixtures
	$(PYTHON) tools/generate_fuzz_corpus.py

$(BUILD_DIR)/test_crc32c: tests/test_crc32c.c src/protocol/crc32c.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(INCLUDES) tests/test_crc32c.c src/protocol/crc32c.c -o $@

$(BUILD_DIR)/test_frame: tests/test_frame.c $(PROTOCOL_SRCS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(INCLUDES) tests/test_frame.c $(PROTOCOL_SRCS) -o $@

$(BUILD_DIR)/test_protocol: tests/test_protocol.c $(PROTOCOL_SRCS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(INCLUDES) tests/test_protocol.c $(PROTOCOL_SRCS) -o $@

test: fixtures $(BUILD_DIR)/test_crc32c $(BUILD_DIR)/test_frame $(BUILD_DIR)/test_protocol
	$(BUILD_DIR)/test_crc32c
	$(BUILD_DIR)/test_frame
	$(BUILD_DIR)/test_protocol
	$(PYTHON) tools/cwp_dump.py tests/hex_fixtures/handshake_init.hex
	$(PYTHON) tools/cwp_dump.py tests/hex_fixtures/error_frame.hex

fuzz-smoke: fuzz-corpus $(BUILD_DIR)
	@if printf '%s\n' 'int LLVMFuzzerTestOneInput(const unsigned char *d, unsigned long s){(void)d;(void)s;return 0;}' | $(CC) -x c - -fsanitize=fuzzer -o $(BUILD_DIR)/fuzzer-check >/dev/null 2>&1; then \
		$(CC) $(CFLAGS) $(INCLUDES) -fsanitize=fuzzer,address tests/fuzz/fuzz_frame_parser.c $(PROTOCOL_SRCS) -o $(BUILD_DIR)/fuzz_frame_parser; \
		$(BUILD_DIR)/fuzz_frame_parser -runs=100 tests/fuzz/corpus; \
	else \
		echo "libFuzzer runtime unavailable for $(CC); skipping fuzz smoke"; \
	fi

clean:
	rm -rf $(BUILD_DIR)
