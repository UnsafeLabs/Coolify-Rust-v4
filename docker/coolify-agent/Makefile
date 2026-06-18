CC ?= cc
CFLAGS ?= -O2 -Wall -Wextra -std=c11
LDLIBS = -lz

coolify-agent: coolify-agent.c
	$(CC) $(CFLAGS) -o $@ coolify-agent.c $(LDLIBS)

clean:
	rm -f coolify-agent

.PHONY: clean
