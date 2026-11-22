//! Stage Pack And Publish The Ordinary Disk Through The Same Graph

const std = @import("std");

const assemble = @import("assemble.zig");
const catalog = @import("../executable/catalog.zig");
const labels = @import("../../staging/strings/command.zig");
const names = @import("../strings/names.zig");
const pack = @import("pack.zig");
const packing = @import("../strings/packing.zig");
const paths = @import("../strings/paths.zig");
const steps = @import("../strings/steps/descriptions.zig");

const Output = @import("../types/executable/artifacts.zig").Output;

pub fn stock(builder: *std.Build, host: *std.Build.Step.Compile, packer: *std.Build.Step.Compile, validator: *std.Build.Step.Compile, outputs: []const Output) *std.Build.Step {
    const staged = assemble.create(builder, host, outputs, null, true);
    const image = pack.image(builder, staged, packer, labels.STABLE_IMAGE, packing.STOCK_IMAGE_MB, catalog.checks(builder, validator, staged));
    const publish = builder.addRunArtifact(host);
    publish.has_side_effects = true;
    publish.addArg(labels.PUBLISH);
    publish.addDirectoryArg(staged);
    publish.addFileArg(image);
    publish.addArg(paths.PUBLISHED_ROOT);
    const target = builder.step(names.STEP_DISK, steps.DISK_DESCRIPTION);
    target.dependOn(&publish.step);
    return target;
}
