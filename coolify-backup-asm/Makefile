NASM ?= nasm
NASMFLAGS ?= -f elf64 -g -F dwarf -I.
LD ?= ld
LDFLAGS ?= -nostdlib -static --no-dynamic-linker -z noexecstack
TARGET := coolify-backup-asm
SRCS := $(wildcard src/*.asm)
OBJS := $(SRCS:.asm=.o)
SIZE_LIMIT := 65536

$(TARGET): $(OBJS)
	$(LD) $(LDFLAGS) -o $@ $^
	@size=$$(stat -c%s $@); \
	if [ $$size -gt $(SIZE_LIMIT) ]; then \
		echo "ERROR: Binary size $$size exceeds 64KB limit ($(SIZE_LIMIT) bytes)"; \
		rm -f $@; \
		exit 1; \
	fi; \
	echo "Binary size: $$size bytes (limit: $(SIZE_LIMIT))"

%.o: %.asm include/*.inc
	$(NASM) $(NASMFLAGS) -o $@ $<

test: $(TARGET)
	@bash tests/test_runner.sh

objdump: $(TARGET)
	@objdump -d $(TARGET)

clean:
	rm -f $(OBJS) $(TARGET)

.PHONY: test clean objdump
