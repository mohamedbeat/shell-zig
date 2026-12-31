const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(allocator: std.mem.Allocator, io: std.Io, ctx: *Context, args: []const []const u8) !RunResult {
    const arg = if (args.len > 0) args[0] else return .@"continue";

    if (registry.isBuiltin(arg)) {
        try ctx.stdout.interface.print("{s} is a shell builtin\n", .{arg});
        return .@"continue";
    }

    if (try registry.resolveBinary(io, allocator, ctx.envs, arg)) |full_path| {
        try ctx.stdout.interface.print("{s} is {s}\n", .{ arg, full_path });
        return .@"continue";
    }

    try ctx.stdout.interface.print("{s}: not found\n", .{arg});
    return .@"continue";
}
