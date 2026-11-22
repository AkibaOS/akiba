//! One Initial Pulse Weaver Handoff

const memory = @import("shared").launch.constants.service.memory;

const Startup = @import("shared").pulse.types.boot.control.Startup;

pub const State = struct {
    PulseID: u64,
    Image: ?[]u8,
    WeaverID: ?u64 = null,
    Confirmed: bool = false,
    HeapEnd: u64 = memory.BASE,
    PulseHeapEnd: u64 = memory.BASE,
    Startup: ?Startup = null,
};
