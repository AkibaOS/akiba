//! Device Kind And Transitional Numeric World Key

pub const Kind = enum(u64) { Keyboard, Framebuffer, Ahci };

pub const Key = struct {
    Kind: Kind,
    Location: u64,
};
