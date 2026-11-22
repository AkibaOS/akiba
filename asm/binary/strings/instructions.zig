//! Native Entry And Invocation Instructions

pub const SECTION = ".text.binary.entry";
pub const ENTRY = ".extern akiba_dispatch\ncallq akiba_dispatch\nud2";
pub const INVOKE = "movq %rdi, %rax\nmovq %rsi, %rdi\nmovq %rdx, %rsi\nmovq %rcx, %rdx\nmovq %r8, %r10\nint $0x80\nretq";
