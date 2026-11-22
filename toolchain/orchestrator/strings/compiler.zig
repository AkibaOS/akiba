//! Shared Native Compiler Target And Backend Options

const std = @import("std");

pub const ARCH: std.Target.Cpu.Arch = .x86_64;
pub const OS: std.Target.Os.Tag = .freestanding;
pub const ABI: std.Target.Abi = .none;
pub const OPTIMIZE: std.builtin.OptimizeMode = .ReleaseSafe;
pub const CODE_MODEL: std.builtin.CodeModel = .small;
pub const RED_ZONE = false;
pub const STRIP = true;
pub const TRIPLE = @tagName(ARCH) ++ "-" ++ @tagName(OS) ++ "-" ++ @tagName(ABI);
pub const OBJECT_ARGS = [_][]const u8{
    "build-obj",                         "-O" ++ @tagName(OPTIMIZE), "-target",         TRIPLE,
    "-mcmodel=" ++ @tagName(CODE_MODEL), "-mno-red-zone",            "-fPIC",           "-fstrip",
    "-fcompiler-rt",                     "-ffunction-sections",      "-fdata-sections",
};
