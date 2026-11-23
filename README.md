# akiba

Drifting from abyss towards the infinity!

![Akiba BootScreen](https://github.com/user-attachments/assets/87b02d8f-89a8-4682-a6a1-81d9fd4584c7)
![Akiba Screenshot](https://github.com/user-attachments/assets/6b582a12-370b-41aa-9bc6-d72665177646)

## Build and boot

Use Make and Zig 0.15.2 from the repository root. Booting also requires x86-64 QEMU and compatible UEFI firmware.

| Make command | Result |
| --- | --- |
| `make`, `make all`, `make disk` | Build the disk image. |
| `make native-build` | Compile production artifacts only. |
| `make hikari`, `make mirai`, `make mkafsdisk` | Build the selected bootloader, kernel or disk tool. |
| `make prepare-filesystem` | Prepare and validate the filesystem; print its staging path without packing or booting. |
| `make run` | Build and boot the disk. |
| `make clean` | Remove the development image, installed outputs and caches. Preserve archived generations. |
| `make test` | Run host checks, then the guest checks only if host checks succeed. |
| `make test-fast` | Run host checks. |
| `make test-guest` | Run the diagnostic guest with its menu. |
| `make test-guest-unattended` | Run the diagnostic guest without the menu. |
| `make test-guest-build` | Build diagnostic artifacts without launching a guest. |
| `make sdk`, `make mkbinary`, `make binaries` | Build the SDK, native compiler frontend or declared binaries. |
| `make info` | Show the build targets and options. |
| `make docker-image`, `make docker-build` | Explicitly build the container toolchain or build the disk inside it. |

Set `ZIG` for another compiler executable, `ZIG_ARGS` for build options, `RUN_ARGS` for QEMU arguments, and `TEST_ARGS` for guest-runner arguments. Make delegates implementation to the Zig graph; it does not select Docker automatically.

| Command | Result |
| --- | --- |
| `zig build` | Compile production artifacts without packing a disk, launching QEMU, or running tests. |
| `zig build disk` | Pack the stock 64 MiB development disk at `iso/akiba.img`. The matching source tree is at `iso/akiba`. |
| `zig build run` | Build and boot the stock disk in QEMU. Guest writes are discarded. Close QEMU to return to the shell. |
| `zig build sdk` | Export the SDK. |
| `zig build test-fast` | Run the host checks explicitly. |
| `zig build test-guest` | Run the diagnostic guest explicitly. Pass `-- --unattended` to bypass its boot menu. |
| `zig build test-guest-runner` | Build the diagnostic runner and disk without launching QEMU. |

When the disk or stage changes, the previous complete generation is retained under `.iso.generations/`. An unchanged build does not create another copy. Keep manually maintained files outside the generated `iso/` directory.

For the stock launch, set `-Dqemu` for a non-default QEMU executable. Set `-Dfirmware-code` and `-Dfirmware-vars` to override firmware discovery (`AKIBA_UEFI_CODE` and `AKIBA_UEFI_VARS` also work). The launcher copies the variables template rather than modifying it. `-Dserial-log` captures serial output, `-Dqmp-port` enables local QMP, and arguments after `--` go to QEMU.
