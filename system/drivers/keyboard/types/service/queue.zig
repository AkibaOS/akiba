//! One Page Of Pending Normalized Key Events

const limits = @import("../../constants/queue.zig");

const Event = @import("sdk").keyboard.types.event.Event;

pub const Queue = struct {
    Events: [limits.BYTES / @sizeOf(Event)]Event = undefined,
    Head: usize = 0,
    Count: usize = 0,
    Lost: bool = false,
};
