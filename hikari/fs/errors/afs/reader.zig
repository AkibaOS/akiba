//! Hikari AFS Adapter Errors

pub const ReadError = error{
    InvalidVolumeHeader,
    ReadFailed,
    AllocationFailed,
    ReleaseFailed,
    NotFound,
    NotAStack,
    UnitTooLarge,
    InvalidSpan,
    InvalidIdentity,
    UnsupportedSpans,
    BTreeError,
};
