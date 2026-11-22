//! World Configuration Refusals

pub const WorldError = error{ OutOfMemory, InvalidWorld, DuplicateService, DuplicatePreference, InvalidPreference, MissingDependency, DependencyCycle };
