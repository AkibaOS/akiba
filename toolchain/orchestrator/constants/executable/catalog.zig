//! First Party Executable Declarations And Transitional Locations

const installed = @import("../../../../shared/location/strings/installed/paths.zig");
const names = @import("../../strings/names.zig");
const paths = @import("../../strings/paths.zig");

const Definition = @import("../../types/executable/definition.zig").Definition;

pub const BINARIES = .{
    .Weaver = Definition{
        .Name = names.MODULE_WEAVER,
        .Root = paths.WEAVER_ROOT,
        .Source = paths.WEAVER_SOURCE,
        .Recipe = .{ .Target = .{ .Binary = .Service }, .Profile = .Fixed },
    },
    .Ahci = Definition{
        .Name = names.EXECUTABLE_AHCI,
        .Root = paths.AHCI_ROOT,
        .Source = paths.AHCI_SOURCE,
        .Recipe = .{ .Target = .{ .Binary = .Driver }, .Profile = .Fixed },
        .Provides = .{ .Interface = .Block, .Version = 1 },
        .Matches = .Ahci,
        .Install = installed.FLAT_AHCI_PATH,
    },
    .Afs = Definition{
        .Name = names.EXECUTABLE_AFS,
        .Root = paths.AFS_ROOT,
        .Source = paths.AFS_SOURCE,
        .Recipe = .{ .Target = .{ .Binary = .Service }, .Profile = .Fixed },
        .Install = installed.FLAT_AFS_PATH,
    },
    .Pulse = Definition{
        .Name = names.EXECUTABLE_PULSE,
        .Root = paths.PULSE_ROOT,
        .Source = paths.PULSE_SOURCE,
        .Recipe = .{ .Target = .Init, .Profile = .Init },
        .Install = installed.FLAT_PULSE_PATH,
    },
    .Keyboard = Definition{
        .Name = names.EXECUTABLE_KEYBOARD,
        .Root = paths.KEYBOARD_ROOT,
        .Source = paths.KEYBOARD_SOURCE,
        .Recipe = .{ .Target = .{ .Binary = .Driver } },
        .Provides = .{ .Interface = .Keyboard, .Version = 1 },
        .Matches = .Keyboard,
        .Install = installed.FLAT_KEYBOARD_PATH,
    },
    .Display = Definition{
        .Name = names.EXECUTABLE_DISPLAY,
        .Root = paths.DISPLAY_ROOT,
        .Source = paths.DISPLAY_SOURCE,
        .Recipe = .{ .Target = .{ .Binary = .Driver } },
        .Provides = .{ .Interface = .Display, .Version = 1 },
        .Matches = .Framebuffer,
        .Install = installed.FLAT_DISPLAY_PATH,
    },
};
