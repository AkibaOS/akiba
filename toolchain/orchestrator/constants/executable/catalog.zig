//! Shipped Native Projects And Their Deployment Destinations

const installed = @import("../../../../shared/location/strings/installed/paths.zig");
const names = @import("../../strings/names.zig");
const paths = @import("../../strings/paths.zig");

const Definition = @import("../../types/executable/definition.zig").Definition;

pub const BINARIES = .{
    .Weaver = Definition{
        .Name = names.MODULE_WEAVER,
        .Root = paths.WEAVER_ROOT,
        .Source = paths.WEAVER_SOURCE,
        .Profile = .Fixed,
        .Destination = .{ .Core = installed.WEAVER_PATH },
    },
    .Ahci = Definition{
        .Name = names.EXECUTABLE_AHCI,
        .Root = paths.AHCI_ROOT,
        .Source = paths.AHCI_SOURCE,
        .Profile = .Fixed,
        .Destination = .{ .Package = .Driver },
    },
    .Afs = Definition{
        .Name = names.EXECUTABLE_AFS,
        .Root = paths.AFS_ROOT,
        .Source = paths.AFS_SOURCE,
        .Profile = .Fixed,
        .Destination = .{ .Package = .Service },
    },
    .Pulse = Definition{
        .Name = names.EXECUTABLE_PULSE,
        .Root = paths.PULSE_ROOT,
        .Source = paths.PULSE_SOURCE,
        .Profile = .Init,
        .Destination = .{ .Core = installed.PULSE_PATH },
    },
    .Keyboard = Definition{
        .Name = names.EXECUTABLE_KEYBOARD,
        .Root = paths.KEYBOARD_ROOT,
        .Source = paths.KEYBOARD_SOURCE,
        .Destination = .{ .Package = .Driver },
    },
    .Display = Definition{
        .Name = names.EXECUTABLE_DISPLAY,
        .Root = paths.DISPLAY_ROOT,
        .Source = paths.DISPLAY_SOURCE,
        .Destination = .{ .Package = .Driver },
    },
};
