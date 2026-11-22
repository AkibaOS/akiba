//! Trusted Initial AFS Driver Startup Parameters

pub const Mount = extern struct {
    WeaverID: u64,
    DiskDriverID: u64,
    LastSector: u64,
};
