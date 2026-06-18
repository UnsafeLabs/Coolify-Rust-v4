AS = as
LD = ld
TARGET = backup-daemon

$(TARGET): $(TARGET).o
	$(LD) -o $@ $<

$(TARGET).o: $(TARGET).s
	$(AS) -o $@ $<

test: $(TARGET)
	node --test

clean:
	rm -f $(TARGET) $(TARGET).o

.PHONY: test clean
