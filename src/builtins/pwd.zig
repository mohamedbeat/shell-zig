const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(ctx: *Context, args: []const []const u8) !RunResult {
    _ = args;
    try ctx.stdout.interface.print("{s}\n", .{ctx.cwd});
    return .@"continue";
}

