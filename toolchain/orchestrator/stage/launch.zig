//! Run The Published Image Through The Portable QEMU Owner

const std = @import("std");

const labels = @import("../../staging/strings/launch/options.zig");
const names = @import("../strings/names.zig");
const options = @import("../strings/stage/launch.zig");
const paths = @import("../strings/paths.zig");
const publication = @import("../../staging/strings/command.zig");
const steps = @import("../strings/steps/descriptions.zig");

pub fn add(builder: *std.Build, host: *std.Build.Step.Compile, disk: *std.Build.Step) void {
    const run = builder.addRunArtifact(host);
    run.stdio = .inherit;
    run.step.dependOn(disk);
    run.addArgs(&.{
        labels.LAUNCH,
        builder.pathJoin(&.{ paths.PUBLISHED_ROOT, publication.STABLE_IMAGE }),
        builder.option([]const u8, options.QEMU, options.QEMU_DESCRIPTION) orelse labels.DEFAULT_QEMU,
        builder.option([]const u8, options.CODE, options.CODE_DESCRIPTION) orelse &.{},
        builder.option([]const u8, options.VARS, options.VARS_DESCRIPTION) orelse &.{},
        builder.fmt(options.NUMBER, .{builder.option(u16, options.PORT, options.PORT_DESCRIPTION) orelse 0}),
        builder.option([]const u8, options.SERIAL, options.SERIAL_DESCRIPTION) orelse &.{},
    });
    if (builder.args) |arguments| run.addArgs(arguments);
    builder.step(names.STEP_RUN, steps.RUN_DESCRIPTION).dependOn(&run.step);
}
