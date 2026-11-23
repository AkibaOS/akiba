//! Aggregate Build Steps

const std = @import("std");

const paths = @import("../strings/paths.zig");
const steps = @import("../strings/steps/descriptions.zig");

pub fn add(builder: *std.Build, bootloader: *std.Build.Step, kernel: *std.Build.Step, disk: *std.Build.Step, binaries: *std.Build.Step) void {
    builder.getInstallStep().dependOn(bootloader);
    builder.getInstallStep().dependOn(kernel);
    builder.getInstallStep().dependOn(disk);
    builder.getInstallStep().dependOn(binaries);

    const clean = builder.step(steps.CLEAN, steps.CLEAN_DESCRIPTION);
    clean.dependOn(&builder.addRemoveDirTree(builder.path(paths.OUTPUT_DIRECTORY)).step);
    clean.dependOn(&builder.addRemoveDirTree(builder.path(paths.LEGACY_CACHE_DIRECTORY)).step);
    clean.dependOn(&builder.addRemoveDirTree(builder.path(paths.PUBLISHED_ROOT)).step);
}
