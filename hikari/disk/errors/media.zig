//! EFI Media Read Outcomes

pub const ReadError = error{ InvalidBuffer, MediaChanged, ReadFailed };
