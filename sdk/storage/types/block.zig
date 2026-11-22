//! Assigned Block Device Description And Read Fields

pub const Read = extern struct {
    Sector: u64,
    Destination: u64,
};
