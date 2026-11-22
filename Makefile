# Transitional aliases for the Zig build graph

.DEFAULT_GOAL := all
.PHONY: all disk run test test-fast test-guest test-guest-build

ZIG ?= zig

all disk:
	@"$(ZIG)" build disk

run:
	@"$(ZIG)" build run

test:
	@"$(ZIG)" build test-fast
	@"$(ZIG)" build test-guest

test-fast:
	@"$(ZIG)" build test-fast

test-guest:
	@"$(ZIG)" build test-guest

test-guest-build:
	@"$(ZIG)" build test-guest-kernel test-guest-runner
