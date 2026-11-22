//! Native ELF Entry And Invocation Bridge

const instructions = @import("binaryasm").strings.instructions;

pub export fn akiba_entry() linksection(instructions.SECTION) callconv(.naked) void {
    asm volatile (instructions.ENTRY ::: .{ .memory = true });
}

pub export fn akiba_invoke() callconv(.naked) void {
    asm volatile (instructions.INVOKE ::: .{ .memory = true });
}
