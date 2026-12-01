//! Firmware Map Conversion Capacity Inputs

const boot = @import("shared").boot;

pub const SERVICES = [_]struct { boot.types.memory.UefiMemoryType, u64 }{
    .{ .BootServicesCode, 0 },
    .{ .BootServicesData, 0 },
    .{ .BootServicesCode, boot.constants.memory.RUNTIME_ATTRIBUTE },
    .{ .BootServicesData, boot.constants.memory.READ_ONLY_ATTRIBUTE },
    .{ .RuntimeServicesData, 0 },
    .{ .ACPIReclaim, 0 },
    .{ .ACPINVS, 0 },
    .{ .Unusable, 0 },
    .{ .LoaderData, 0 },
};

pub const COUNT: u32 = 513;
pub const STRIDE: u32 = 48;
pub const WIDE_STRIDE: u32 = 4104;
