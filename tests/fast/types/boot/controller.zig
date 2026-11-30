//! Scripted I8042 Port Response And Command Trace

pub const Fixture = struct {
    Absent: bool = false,
    Busy: bool = false,
    Pending: ?u8 = null,
    PortReply: ?u8 = 0,
    Configuration: u8 = 0x46,
    StatusReads: usize = 0,
    DataReads: usize = 0,
    Commands: [5]u8 = undefined,
    CommandCount: usize = 0,
    Written: ?u8 = null,
};
