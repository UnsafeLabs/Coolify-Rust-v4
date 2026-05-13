NASM ?= nasm
LD ?= ld
NASMFLAGS ?= -f elf64 -Wall -Werror
LDFLAGS ?= -nostdlib -static -z noexecstack
TARGET := coolify-backup-asm
SRCS := src/main.asm
OBJS := $(SRCS:.asm=.o)
SIZE_LIMIT := 65536

all: $(TARGET)

$(TARGET): $(OBJS)
	$(LD) $(LDFLAGS) -o $@ $^
	@size=$$(stat -c%s $@); \
	if [ $$size -gt $(SIZE_LIMIT) ]; then \
		echo "ERROR: Binary size $$size exceeds 64KB limit ($(SIZE_LIMIT) bytes)"; \
		rm -f $@; \
		exit 1; \
	fi; \
	echo "Binary size: $$size bytes (limit: $(SIZE_LIMIT))"

%.o: %.asm
	$(NASM) $(NASMFLAGS) -o $@ $<

test: $(TARGET)
	bash tests/test_runner.sh

clean:
	rm -f $(OBJS) $(TARGET)

.PHONY: all test clean
