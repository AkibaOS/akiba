//! Trusted Initial AFS Service Mount Parameters

pub const Mount = extern struct {
    WeaverID: u64,
    BlockProviderID: u64,
    LastSector: u64,
};
