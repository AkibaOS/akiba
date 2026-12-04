//! Private Pulse Service Snapshot

const identity = @import("shared").location.constants.installed.identity;

pub const Phase = enum(u64) { Starting, Running, Degraded, Stopping, Stopped };
pub const Reason = enum(u64) { None, NoDevice, NoCompatible, Ambiguous, PreferenceInvalid, ServiceUnavailable, ProtocolMismatch, DeviceRemoved };
pub const MatchTier = enum(u64) { None, Compatible, Hardware };
pub const Selection = enum(u64) { None, Automatic, Preferred, BootPinned };

pub const Snapshot = extern struct {
    Phase: Phase,
    Count: u64,
    ID: u64 = 0,
    Stage: u64 = 0,
    Starts: u64 = 0,
    Failures: u64 = 0,
    StartedAt: u64 = 0,
    StoppedAt: u64 = 0,
    WeaverID: u64,
    AfsID: u64,
    DiskID: u64,
    InstanceID: u64 = 0,
    Refusal: Reason = .None,
    Selection: Selection = .None,
    MatchTier: MatchTier = .None,
    MatchOrder: u64 = 0,
    BinaryLength: u64 = 0,
    Binary: [identity.MAX_BYTES]u8 = @splat(0),
};
