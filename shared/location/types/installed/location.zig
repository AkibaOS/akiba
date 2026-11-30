//! Installed Bundle Locations And Members

pub const Kind = enum { Binary, Driver, Service };
pub const Scope = enum { SystemBinary, UserBinary, SystemDriver, SystemService };
pub const Member = enum { Manifest, Binary };
