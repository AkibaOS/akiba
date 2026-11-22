//! Native QEMU Options And Supported Firmware Filenames

const builtin = @import("builtin");

pub const LAUNCH = "launch";
pub const DEFAULT_QEMU = if (builtin.os.tag == .windows) "qemu-system-x86_64.exe" else "qemu-system-x86_64";
pub const PATH_ENV = "PATH";
pub const PROFILE_ENV = "USERPROFILE";
pub const CODE_ENV = "AKIBA_UEFI_CODE";
pub const VARS_ENV = "AKIBA_UEFI_VARS";
pub const QEMU_SHARE = "share";
pub const ADJACENT_SHARE = "../share/qemu";
pub const SCOOP_SHARE = "scoop/apps/qemu/current/share";
pub const DEFAULT_FIRMWARE_DIRS = [_][]const u8{ "/usr/share/OVMF", "/usr/share/edk2/x64", "/usr/share/edk2/ovmf", "/usr/share/qemu" };
pub const FIRMWARE_PAIRS = [_][2][]const u8{
    .{ "edk2-x86_64-code.fd", "edk2-i386-vars.fd" },
    .{ "OVMF_CODE.fd", "OVMF_VARS.fd" },
    .{ "OVMF_CODE_4M.fd", "OVMF_VARS_4M.fd" },
    .{ "OVMF_CODE.4m.fd", "OVMF_VARS.4m.fd" },
};
pub const SINGLE_FIRMWARE = "OVMF.fd";
pub const TEMPORARY_VARS = "vars.fd";
pub const DRIVE = "-drive";
pub const CODE = "if=pflash,format=raw,readonly=on,file={s}";
pub const VARS = "if=pflash,format=raw,file={s}";
pub const DISK = "file={s},format=raw";
pub const SERIAL_FILE = "file:{s}";
pub const STDIO = "stdio";
pub const QMP = "-qmp";
pub const QMP_ADDRESS = "tcp:127.0.0.1:{d},server=on,wait=off";
pub const FLAGS = [_][]const u8{ "-M", "q35", "-accel", "tcg", "-m", "2048M", "-snapshot", "-no-reboot", "-name", "Akiba" };
pub const SERIAL = "-serial";
