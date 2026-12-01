MPICC ?= mpicc
CFLAGS ?= -O2 -Wall -Wextra -std=c11
LDFLAGS ?= -lm

TARGETS := pi matmul

.PHONY: all clean install

all: $(TARGETS)

pi: pi.c
	$(MPICC) $(CFLAGS) -o $@ $< $(LDFLAGS)

matmul: matmul.c
	$(MPICC) $(CFLAGS) -o $@ $< $(LDFLAGS)

install: $(TARGETS)
	install -d /shared/bin
	install -m 0755 $(TARGETS) /shared/bin/

clean:
	rm -f $(TARGETS)
