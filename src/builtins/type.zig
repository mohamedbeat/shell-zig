const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(ctx: *Context, args: []const []const u8) !RunResult {
    const arg = if (args.len > 0) args[0] else return .@"continue";

    if (registry.isBuiltin(arg)) {
        try ctx.stdout.interface.print("{s} is a shell builtin\n", .{arg});
        return .@"continue";
    }

    if (registry.resolveBinary(ctx.io, ctx.allocator, ctx.envs, arg)) |full_path| {
        try ctx.stdout.interface.print("{s} is {s}\n", .{ arg, full_path });
        return .@"continue";
    }

    try ctx.stdout.interface.print("{s}: not found\n", .{arg});
    return .@"continue";
}

