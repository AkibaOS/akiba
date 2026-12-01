//! Timed Call Failure Evidence

pub const WAIT = "  Timed fixture wait: ticks %d, watchdog %d, armed %d, expired %d, Thread status %d, step %d\n";
pub const RESULT = "  Timed call result: status %d, value %d, delivered %d\n";
pub const LATE_REPLY = "Postman rejects a delivered reply after deadline expiry even before the caller resumes";
