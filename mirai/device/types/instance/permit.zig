//! Kernel Reference To An Outstanding Leased Operation

pub const Permit = struct {
    Instance: u64,
    Lease: u64,
    Ticket: u64,
};

pub const Completion = enum { Live, Revoked };
