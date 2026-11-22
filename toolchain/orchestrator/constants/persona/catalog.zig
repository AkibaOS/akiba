//! First Party Persona Binary Declarations

const installed = @import("../../../../shared/location/strings/installed/paths.zig");
const names = @import("../../strings/names.zig");
const paths = @import("../../strings/paths.zig");

const Definition = @import("../../types/persona/definition.zig").Definition;

pub const BINARIES = .{
    .Weaver = Definition{ .Name = names.MODULE_WEAVER, .Root = paths.WEAVER_ROOT, .Source = paths.WEAVER_SOURCE, .Profile = .Fixed, .Linker = paths.WEAVER_LINKER },
    .Ahci = Definition{ .Name = names.EXECUTABLE_AHCI, .Root = paths.AHCI_ROOT, .Source = paths.AHCI_SOURCE, .Profile = .Fixed, .Linker = paths.AHCI_LINKER, .Install = installed.FLAT_AHCI_PATH },
    .Afs = Definition{ .Name = names.EXECUTABLE_AFS, .Root = paths.AFS_ROOT, .Source = paths.AFS_SOURCE, .Profile = .Fixed, .Linker = paths.AFS_LINKER, .Install = installed.FLAT_AFS_PATH },
    .Pulse = Definition{ .Name = names.EXECUTABLE_PULSE, .Root = paths.PULSE_ROOT, .Source = paths.PULSE_SOURCE, .Profile = .Pulse, .Linker = paths.PULSE_LINKER, .Install = installed.FLAT_PULSE_PATH },
    .Keyboard = Definition{ .Name = names.EXECUTABLE_KEYBOARD, .Root = paths.KEYBOARD_ROOT, .Source = paths.KEYBOARD_SOURCE, .Install = installed.FLAT_KEYBOARD_PATH },
    .Display = Definition{ .Name = names.EXECUTABLE_DISPLAY, .Root = paths.DISPLAY_ROOT, .Source = paths.DISPLAY_SOURCE, .Install = installed.FLAT_DISPLAY_PATH },
};
