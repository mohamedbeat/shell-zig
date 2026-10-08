const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(_: *Context, _: []const []const u8) !RunResult {
    return .exit;
}

