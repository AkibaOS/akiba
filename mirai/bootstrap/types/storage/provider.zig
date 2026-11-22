//! Initial Boot Volume And Its Authorized Provider Binding

const Volume = @import("shared").boot.types.volume.Volume;

pub const Binding = struct {
    InstanceID: u64,
    PulseID: u64,
    DriverID: u64,
    Volume: Volume,
    Confirmed: bool = false,
    AfsID: ?u64 = null,
};
