# akiba

Drifting from abyss towards the infinity!

![Akiba BootScreen](https://github.com/user-attachments/assets/87b02d8f-89a8-4682-a6a1-81d9fd4584c7)
![Akiba Screenshot](https://github.com/user-attachments/assets/6b582a12-370b-41aa-9bc6-d72665177646)

## Build and boot

Use Zig 0.15.2 from the repository root. Booting also requires x86-64 QEMU and compatible UEFI firmware.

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
