//! Build Step Descriptions

pub const HIKARI_DESCRIPTION = "Build Hikari bootloader";
pub const MIRAI_DESCRIPTION = "Build Mirai kernel";
pub const PULSE_DESCRIPTION = "Build the standalone Pulse ELF";
pub const MKAFSDISK_DESCRIPTION = "Build mkafsdisk tool";
pub const CLEAN = "clean";
pub const CLEAN_DESCRIPTION = "Remove build artifacts";

pub const FONTPREVIEW_DESCRIPTION = "Build the host font preview tool";
pub const FAST_CHECKS_DESCRIPTION = "Run fast host checks";
pub const GUEST_CHECKS_DESCRIPTION = "Build the separate guest check kernel";
pub const STAGE_ASSEMBLY = "Assemble the exact image staging tree";
pub const STAGE_RESOURCE = "Cannot stage declared resource {s}: {s}";
pub const STAGE_EXECUTION = "Unable to start the staging tool: {s}";
pub const STAGE_INPUT = "Unable to write the staging recipe: {s}";
pub const STAGE_EXIT = "Staging tool did not finish successfully: {any}";
pub const DISK_DESCRIPTION = "Build and publish the stock Akiba disk image";
pub const PREPARE_DESCRIPTION = "Prepare and validate the stock filesystem without packing or booting";
pub const RUN_DESCRIPTION = "Build and boot the stock image in QEMU";
pub const GUEST_DESCRIPTION = "Run the manual diagnostic guest checks";
pub const GUEST_RUNNER_DESCRIPTION = "Build the portable manual guest runner";
pub const PACK_EXECUTION = "Unable to start disk packer: {s}";
pub const PACK_PROGRESS = "Invalid disk packer progress: {s}";
pub const PACK_INCOMPLETE = "Disk packer did not report all units copied";
pub const PACK_EXIT = "Disk packer did not finish successfully: {any}";
pub const PACK_STATISTICS = "Disk packer reported invalid image statistics: {s}";
pub const PACK_IMAGE_MISSING = "Packed disk image is missing or invalid: {s}";
