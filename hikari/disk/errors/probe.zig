//! EFI Acquisition And Shared GPT Validation Outcomes

const MediaError = @import("hikari").disk.errors.media.ReadError;
const VerifyError = @import("shared").gpt.errors.read.verification.VerifyError;

pub const ProbeError = MediaError || VerifyError || error{ AllocationFailed, ReleaseFailed };
