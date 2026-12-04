//! Scoped Device Inventory Subscription

const Thread = @import("mirai").thread.types.thread.Thread;

pub const Observer = struct {
    Thread: *Thread,
    Generation: u64,
    Acknowledged: u64,
};
