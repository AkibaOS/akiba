//! Hardware Device Probe Labels

pub const SERIAL = "emergency serial remains available after actual boot output";
pub const TIMER = "actual PIT interrupts advance the monotonic driver tick count";
pub const PRESENTATION = "the installed display driver presents valid rectangles and refuses an edge crossing";
pub const NORMALIZED = "the installed keyboard driver returns exactly one typed event for each injected key";
pub const KEYBOARD = "injected keyboard input reaches the real IRQ scan-code handler";
pub const INSTANCES = "boot keyboard and scanout are distinct device instances";
pub const PENDING_ASSIGNMENT = "an unpublished device reservation cannot be used by its Kata";
pub const DEVICE_CONTENTION = "a second Kata cannot reserve the same pending device";
pub const REBOUND_ASSIGNMENT = "destroying an unpublished Kata releases its instance without reusing assignment handles";
pub const REBOUND_DRIVER = "Pulse reattaches the keyboard instance to a new Kata after the old driver stops";
pub const REBOUND_SURFACE = "Pulse reattaches the scanout surface after its display driver stops";
pub const STALE_SURFACE = "a valid row cannot present through an old surface assignment while the fresh assignment succeeds";
pub const INVENTORY_WIRE = "Pulse receives exact address-free inventory and distinct end cursor and copy results";
pub const INVENTORY_AUTHORITY = "an unrelated Kata cannot enumerate the system device inventory";
pub const INVENTORY_DISKS = "device inventory lists both real disk instances under distinct ordered identities and rejects an invalid cursor";
pub const INVENTORY_UNAVAILABLE = "device inventory retains a disabled assignment without advertising it as available";
pub const UNRELATED_DISK = "both attached disks refuse an unrelated reader without copying sector bytes";
pub const TWO_DISKS = "separate AHCI controllers serve distinct primary and secondary disk contents";
pub const REBOUND_DISK = "the secondary disk rebinds without interrupting the primary volume";
pub const STALE_DISK = "an old block handle is refused while the new assignment reads the secondary disk";
pub const BLOCKED_CONTROLLER = "an unavailable controller refuses reassignment while another controller remains usable";
pub const DISK_CLEANUP = "secondary disk fixture could not discard its unpublished Kata";
pub const READ_REFUSAL = "a refused out-of-range block request does not retire a healthy driver";
pub const UNAVAILABLE_READY = "an unavailable AHCI assignment cannot acknowledge service readiness";
