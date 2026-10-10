const std = @import("std");
const registry = @import("../registry.zig");
const Context = registry.Context;
const RunResult = registry.RunResult;

pub fn run(allocator: std.mem.Allocator, io: std.Io, ctx: *Context, args: []const []const u8) !RunResult {
    // HOME fetched exactly once. Fail here or not at all.
    const home = ctx.envs.get("HOME") orelse {
        try ctx.stdout.interface.print("cd: HOME not set\n", .{});
        return .@"continue";
    };

    const target = if (args.len == 0)
        home
    else
        try expand_tilde(allocator, home, args[0]);

    std.process.setCurrentPath(io, target) catch |e| {
        const msg = switch (e) {
            error.FileNotFound => "No such file or directory",
            error.NotDir => "Not a directory",
            error.AccessDenied => "Permission denied",
            error.NameTooLong => "File name too long",
            else => "Unknown error",
        };
        try ctx.stdout.interface.print("cd: {s}: {s}\n", .{ target, msg });
        return .@"continue";
    };

    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const n = try std.process.currentPath(io, &buf);
    ctx.cwd = try allocator.dupe(u8, buf[0..n]);
    return .@"continue";
}

pub fn expand_tilde(allocator: std.mem.Allocator, home: []const u8, arg: []const u8) ![]const u8 {
    if (std.mem.eql(u8, arg, "~"))
        return home;
    if (std.mem.startsWith(u8, arg, "~/"))
        return std.fmt.allocPrint(allocator, "{s}/{s}", .{ home, arg[2..] });
    return arg;
}
