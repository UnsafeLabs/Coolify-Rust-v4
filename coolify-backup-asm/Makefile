NASM = nasm
NASMFLAGS = -f elf64 -g -F dwarf
LD = ld
LDFLAGS = -nostdlib -static --no-dynamic-linker -z noexecstack

SRCS = $(wildcard src/*.asm src/**/*.asm)
OBJS = $(SRCS:.asm=.o)

coolify-backup-asm: $(OBJS)
	$(LD) $(LDFLAGS) -o $@ $^
	@size=$$(stat -c%s $@); \
	if [ $$size -gt 65536 ]; then \
		echo "ERROR: Binary size $$size exceeds 64KB limit"; \
		rm $@; \
		exit 1; \
	fi
	@echo "Binary size: $$(stat -c%s $@) bytes (limit: 65536)"

%.o: %.asm
	$(NASM) $(NASMFLAGS) -o $@ $<

test: coolify-backup-asm
	@bash tests/test_runner.sh

clean:
	rm -f $(OBJS) coolify-backup-asm

.PHONY: test clean
