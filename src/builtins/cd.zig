const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(ctx: *Context, args: []const []const u8) !RunResult {
    if (args.len < 1) {
        try ctx.stdout.interface.print("Not enought arguments\n", .{});
        return .@"continue";
    }

    std.process.setCurrentPath(ctx.io, args[0]) catch |e| {
        const msg = switch (e) {
            error.FileNotFound => "no such file or directory",
            error.NotDir => "not a directory",
            error.AccessDenied => "permission denied",
            error.NameTooLong => "file name too long",
            else => "unknown error",
        };
        try ctx.stdout.interface.print("cd: {s}: {s}\n", .{ args[0], msg });
        return .@"continue";
    };

    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const n = try std.process.currentPath(ctx.io, &buf);
    ctx.cwd = try ctx.allocator.dupe(u8, buf[0..n]);
    return .@"continue";
}
