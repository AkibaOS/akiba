# //! Make Command Interface For The Native Zig Build Graph

.DEFAULT_GOAL := build
.PHONY: build prepare run clean test docker help

ZIG ?= zig
ZIG_ARGS ?=
TARGET ?= disk
MODE ?= all
UNATTENDED ?= 0
ACTION ?= build
RUN_ARGS ?=
TEST_ARGS ?=
DOCKER_SOURCE ?=

build: export AKIBA_BUILD_TARGET := $(TARGET)
build:
	@set -eu; \
	if [ "$$AKIBA_BUILD_TARGET" = compile ]; then \
		"$(ZIG)" build $(ZIG_ARGS); \
	else \
		"$(ZIG)" build "$$AKIBA_BUILD_TARGET" $(ZIG_ARGS); \
	fi

prepare:
	@"$(ZIG)" build prepare-filesystem $(ZIG_ARGS)

run:
	@"$(ZIG)" build run $(ZIG_ARGS) $(if $(strip $(RUN_ARGS)),-- $(RUN_ARGS))

clean:
	@"$(ZIG)" build clean $(ZIG_ARGS)
	@rm -rf -- .zig-cache

test: export AKIBA_TEST_MODE := $(MODE)
test: export AKIBA_TEST_UNATTENDED := $(UNATTENDED)
test:
	@set -eu; \
	case "$$AKIBA_TEST_MODE:$$AKIBA_TEST_UNATTENDED" in \
		all:0|all:1|host:0|host:1|guest:0|guest:1|build:0|build:1) ;; \
		*) printf '%s\n' 'Use MODE=all|host|guest|build and UNATTENDED=0|1.' >&2; exit 2 ;; \
	esac; \
	if [ "$$AKIBA_TEST_MODE" = all ] || [ "$$AKIBA_TEST_MODE" = host ]; then \
		"$(ZIG)" build test-fast --summary all $(ZIG_ARGS); \
	fi; \
	if [ "$$AKIBA_TEST_MODE" = all ] || [ "$$AKIBA_TEST_MODE" = guest ]; then \
		if [ "$$AKIBA_TEST_UNATTENDED" = 1 ]; then \
			"$(ZIG)" build test-guest $(ZIG_ARGS) -- --unattended $(TEST_ARGS); \
		else \
			"$(ZIG)" build test-guest $(ZIG_ARGS) $(if $(strip $(TEST_ARGS)),-- $(TEST_ARGS)); \
		fi; \
	elif [ "$$AKIBA_TEST_MODE" = build ]; then \
		"$(ZIG)" build hikari mkafsdisk test-guest-kernel test-guest-runner $(ZIG_ARGS); \
	fi

docker: export AKIBA_DOCKER_ACTION := $(ACTION)
docker: export DOCKER_SOURCE := $(DOCKER_SOURCE)
docker: export MSYS_NO_PATHCONV := 1
docker: export MSYS2_ARG_CONV_EXCL := *
docker:
	@set -eu; \
	case "$$AKIBA_DOCKER_ACTION" in \
		image|build) ;; \
		*) printf '%s\n' 'Use ACTION=image|build.' >&2; exit 2 ;; \
	esac; \
	if [ "$$AKIBA_DOCKER_ACTION" = build ]; then \
		source="$${DOCKER_SOURCE:-}"; \
		if [ -z "$$source" ]; then \
			source=$$(pwd -P && printf .); source=$${source%.}; source=$${source%?}; \
		fi; \
		if [ "$$(printf '%s' "$$source" | tr -d '\r\n')" != "$$source" ]; then \
			printf '%s\n' 'Docker source paths cannot contain line breaks.' >&2; exit 2; \
		fi; \
		case "$$source" in \
			*','*|*'"'*) printf '%s\n' 'Docker source paths cannot contain commas or double quotes.' >&2; exit 2 ;; \
		esac; \
		if command -v cygpath >/dev/null 2>&1; then source=$$(cygpath -m "$$source"); fi; \
	fi; \
	docker build --platform linux/amd64 -t akiba-builder ./toolchain; \
	if [ "$$AKIBA_DOCKER_ACTION" = build ]; then \
		docker run --rm --platform linux/amd64 --mount "type=bind,source=$$source,target=/akiba" akiba-builder zig build disk $(ZIG_ARGS); \
	fi

help:
	@printf '%s\n' \
		'make [build]                 Build the disk image.' \
		'make build TARGET=compile    Compile only; do not pack or boot.' \
		'make build TARGET=<target>   Build hikari, mirai, mkafsdisk, binaries, sdk or mkbinary.' \
		'make prepare                Prepare and validate the filesystem without packing.' \
		'make run                    Build and boot the disk.' \
		'make clean                  Remove generated outputs and caches; keep recovery archives.' \
		'make test                   Run host checks, then guest checks.' \
		'make test MODE=host          Run host checks only.' \
		'make test MODE=guest         Run guest checks only.' \
		'make test MODE=build         Build diagnostic artifacts without running tests.' \
		'make test UNATTENDED=1       Bypass the guest menu.' \
		'make docker [ACTION=build]  Build the disk in the explicit container toolchain.' \
		'make docker ACTION=image    Build the container toolchain only.' \
		'ZIG, ZIG_ARGS, RUN_ARGS and TEST_ARGS override the compiler or forward arguments.'
