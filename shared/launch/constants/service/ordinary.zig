//! Ordinary SDK Entry Record And Guarded Stack Locations

const memory = @import("common").constants.memory;
const postman = @import("sdk").postman.constants.protocol;
const record = @import("sdk").entry.constants.record.layout;

pub const RECORD_BASE: u64 = 0x0000600000000000;
pub const RECORD_END: u64 = RECORD_BASE + ((postman.MAX_PAYLOAD_BYTES + record.HEADER_BYTES + memory.sizes.PAGE_MASK) & ~memory.sizes.PAGE_MASK);
pub const STACK_PAGES: u64 = 16;
pub const STACK_END: u64 = memory.layout.USER_SPACE_END + 1;
pub const STACK_BASE: u64 = STACK_END - (STACK_PAGES + 1) * memory.sizes.PAGE_SIZE;
pub const LOWER_GUARD: u64 = STACK_BASE - memory.sizes.PAGE_SIZE;
