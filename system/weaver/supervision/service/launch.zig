//! Construct Installed Binaries For Their Authenticated Requester

const bundle = @import("shared").bundle.installed;
const invoke = @import("shared").invocation.call.native;
const layout = @import("weaver").supervision.constants.service.layout;
const limits = @import("shared").bundle.constants.contract;
const memory = @import("weaver").memory.arena;
const policy = @import("common").constants.memory;
const source = @import("weaver").library.ipc.source;
const transaction = @import("weaver").launch.transaction.run;
const wire = @import("shared").launch.types.provision;

const BinaryType = @import("shared").bundle.types.manifest.recipe.BinaryType;
const Channel = @import("weaver").launch.types.request.Channel;
const Request = @import("shared").launch.types.service.request.Request;
const Scope = @import("shared").location.types.installed.location.Scope;

pub fn start(endpoint: u64, request: Request, ticket: u64, launcher: u64, expected: BinaryType) !u64 {
    const allocator = memory.reset();
    var client = source.client(endpoint);
    const reader = bundle.source.fromAfs(&client);
    const scope: Scope = if (expected == .Driver) .SystemDriver else .SystemBinary;
    const active = try bundle.resolve.open(reader, allocator, scope, request.Identity, limits.MAX_EXECUTABLE_BYTES);
    defer allocator.free(active.Bytes);
    if (active.Description.Type != expected) return error.TypeMismatch;
    var afs = endpoint;
    const provider = source.source(&afs);
    const channel: Channel = .{ .Ticket = ticket, .Context = &afs, .Invoke = provision };
    return transaction.run(allocator, provider, active.Bytes, .{
        .Policy = .{
            .MinimumAddress = policy.sizes.PAGE_SIZE,
            .MaximumAddress = policy.layout.USER_SPACE_END,
            .MaximumPages = policy.layout.USER_SPACE_END / policy.sizes.PAGE_SIZE,
        },
        .StackBase = layout.STACK_BASE,
        .StackPages = layout.STACK_PAGES,
        .RecordBase = layout.RECORD_BASE,
        .LauncherID = launcher,
        .Identity = request.Identity,
        .Parameters = request.Parameters,
    }, channel);
}

fn provision(_: *anyopaque, ticket: u64, operation: wire.Operation, argument: u64, protection: wire.Protection) wire.Result {
    const result = invoke.call(.Provision, ticket, @intFromEnum(operation), argument, @intFromEnum(protection));
    return .{ .Status = result.Status, .Value = result.Value };
}
