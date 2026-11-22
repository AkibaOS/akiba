//! Native QEMU Launch Input And Matched Firmware Media

pub const Request = struct {
    Image: []const u8,
    Qemu: []const u8,
    Code: []const u8,
    Vars: []const u8,
    Port: u16,
    Serial: []const u8,
    Extra: []const []const u8,
};

pub const Firmware = struct {
    Code: []const u8,
    Vars: ?[]const u8,
};
