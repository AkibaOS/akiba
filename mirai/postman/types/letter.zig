//! Copied Letter Views

const Header = @import("sdk").postman.types.letter.Header;

pub const View = struct {
    Header: Header,
    Payload: []const u8,
};

pub const Outcome = union(enum) {
    Reply: View,
    Returned: u64,
};
