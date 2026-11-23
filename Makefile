# //! Make Command Interface For The Native Zig Build Graph

.DEFAULT_GOAL := all
.PHONY: all clean run docker-image docker-build native-build hikari mirai mkafsdisk prepare-filesystem disk info test test-fast test-guest test-guest-unattended test-guest-build sdk mkbinary binaries

ZIG ?= zig
ZIG_ARGS ?=
RUN_ARGS ?=
TEST_ARGS ?=
DOCKER_SOURCE = $(CURDIR)
ifeq ($(OS),Windows_NT)
DOCKER_SOURCE = $(shell cygpath -m "$(CURDIR)")
endif

all disk:
	@"$(ZIG)" build disk $(ZIG_ARGS)

native-build:
	@"$(ZIG)" build $(ZIG_ARGS)

hikari mirai mkafsdisk sdk mkbinary binaries:
	@"$(ZIG)" build "$@" $(ZIG_ARGS)

prepare-filesystem:
	@"$(ZIG)" build prepare-filesystem $(ZIG_ARGS)

clean:
	@"$(ZIG)" build clean $(ZIG_ARGS)
	@rm -rf -- .zig-cache

run:
	@"$(ZIG)" build run $(ZIG_ARGS) $(if $(strip $(RUN_ARGS)),-- $(RUN_ARGS))

test:
	@"$(ZIG)" build test-fast --summary all $(ZIG_ARGS)
	@"$(ZIG)" build test-guest $(ZIG_ARGS) $(if $(strip $(TEST_ARGS)),-- $(TEST_ARGS))

test-fast:
	@"$(ZIG)" build test-fast --summary all $(ZIG_ARGS)

test-guest:
	@"$(ZIG)" build test-guest $(ZIG_ARGS) $(if $(strip $(TEST_ARGS)),-- $(TEST_ARGS))

test-guest-unattended:
	@"$(ZIG)" build test-guest $(ZIG_ARGS) -- --unattended $(TEST_ARGS)

test-guest-build:
	@"$(ZIG)" build hikari mkafsdisk test-guest-kernel test-guest-runner $(ZIG_ARGS)

info:
	@"$(ZIG)" build --help $(ZIG_ARGS)

docker-image:
	@docker build --platform linux/amd64 -t akiba-builder ./toolchain

docker-build: export MSYS_NO_PATHCONV := 1
docker-build: export MSYS2_ARG_CONV_EXCL := *
docker-build: docker-image
	@docker run --rm --platform linux/amd64 --mount "type=bind,source=$(DOCKER_SOURCE),target=/akiba" akiba-builder zig build disk $(ZIG_ARGS)
