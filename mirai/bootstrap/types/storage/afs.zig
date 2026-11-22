//! Initial AFS Service Admission State

pub const Started = struct {
    PulseID: u64,
    ServiceID: u64,
    Confirmed: bool = false,
};
