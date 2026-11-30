//! Stage And Image Publication Names

pub const STAGE = "stage";
pub const DESCRIBE = "describe";
pub const PREPARED = "Prepared filesystem: {s}\n";
pub const PUBLISH = "publish";
pub const TREE = "tree";
pub const STABLE_TREE = "akiba";
pub const STABLE_IMAGE = "akiba.img";
pub const PUBLICATION_LOCK = ".publish-lock";
pub const GENERATIONS_FORMAT = ".{s}.generations";
pub const TEMPORARY_PREFIX = ".staging-";
pub const LEGACY_HISTORY_PREFIX = "akiba.history.";
pub const PREVIOUS = "previous";
pub const TEMPORARY_FORMAT = TEMPORARY_PREFIX ++ "{x}";
pub const PRESERVED = "Previous disk and source generation retained at {s}\n";
pub const UNCHANGED = "Disk image and source stage unchanged at {s}\n";
pub const PUBLISHED = "Disk image published at {s}\n";
pub const STAGE_ACTIVATION = "activate prepared source tree";
pub const ARCHIVE_GENERATION = "archive previous generation";
pub const ACTIVATE_GENERATION = "activate packed generation";
pub const RESTORE_GENERATION = "restore previous generation";
pub const MOVE_FAILED = "Cannot {s}: {s} -> {s}: {s}\n";
pub const PREPARE_FAILED = "Cannot prepare the packed generation for {s}: {s}\n";
pub const LOCK_FAILED = "Cannot lock publication of {s}: {s}\n";
pub const CLEANUP_FAILED = "Cannot remove owned staging scratch {s}: {s}\n";
pub const ROLLBACK_FAILED = "Cannot restore prior stage automatically; retained at {s}\n";
