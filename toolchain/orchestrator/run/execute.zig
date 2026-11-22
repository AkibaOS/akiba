//! Build Graph Assembly

const std = @import("std");

const bootloader = @import("../bootloader/bootloader.zig");
const catalog = @import("../executable/catalog.zig");
const disk = @import("../disk/disk.zig");
const kernel = @import("../kernel/kernel.zig");
const modules = @import("../modules/modules.zig");
const native = @import("../executable/native.zig");
const paths = @import("../strings/paths.zig");
const preview = @import("../preview/preview.zig");
const staging = @import("../stage/stage.zig");
const steps = @import("../steps/steps.zig");
const tests = @import("../tests/tests.zig");
const tool = @import("../executable/tool.zig");

pub fn build(builder: *std.Build) void {
    const module_set = modules.create.create(builder);
    native.exportSdk(builder, module_set.BinaryEntry);
    const binary_tool = tool.artifact(builder, module_set);
    tool.install(builder, binary_tool);
    const bootloader_artifact = bootloader.compile.artifact(builder, module_set, false);
    const disk_artifact = disk.compile.artifact(builder, module_set);
    const kernel_artifact = kernel.compile.artifact(builder, module_set, null);
    const binaries = catalog.build(builder, module_set);
    const outputs = catalog.outputs(builder, &binaries, &.{
        .{ .Path = paths.HIKARI_OUTPUT, .File = bootloader_artifact.getEmittedBin() },
        .{ .Path = paths.MIRAI_OUTPUT, .File = kernel_artifact.getEmittedBin() },
    });
    _ = preview.compile.add(builder, module_set);
    steps.aggregate.add(builder, bootloader.compile.install(builder, bootloader_artifact), kernel.compile.install(builder, kernel_artifact), disk.compile.install(builder, disk_artifact), catalog.install(builder, &binaries));
    const stage_tool = staging.tool.artifact(builder, module_set);
    const publish = staging.publish.stock(builder, stage_tool, disk_artifact, binary_tool, outputs);
    staging.launch.add(builder, stage_tool, publish);
    tests.compile.add(builder, module_set, bootloader_artifact, disk_artifact, stage_tool, binary_tool, outputs, &binaries);
}
