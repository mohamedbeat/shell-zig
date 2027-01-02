const std = @import("std");

/// Shared state every builtin receives. Keeps builtin signatures uniform.
pub const Context = struct {
    envs: *std.process.Environ.Map,
    stdout: *std.Io.File.Writer,
};

/// What the shell loop should do after a builtin finishes.
pub const RunResult = enum { @"continue", exit };

pub const Builtin = struct {
    name: [:0]const u8,
    run: *const fn (allocator: std.mem.Allocator, io: std.Io, ctx: *Context, args: []const []const u8) anyerror!RunResult,
};

const pwd = @import("builtins/pwd.zig");
const echo = @import("builtins/echo.zig");
const exit_cmd = @import("builtins/exit.zig");
const type_cmd = @import("builtins/type.zig");
const cd = @import("builtins/cd.zig");
const jobs = @import("builtins/jobs.zig");

/// Single source of truth for builtin names. Add a builtin here + its file.
pub const builtins = [_]Builtin{ .{ .name = "exit", .run = exit_cmd.run }, .{ .name = "echo", .run = echo.run }, .{ .name = "pwd", .run = pwd.run }, .{ .name = "type", .run = type_cmd.run }, .{ .name = "cd", .run = cd.run }, .{ .name = "jobs", .run = jobs.run } };

pub fn lookup(name: []const u8) ?*const Builtin {
    for (&builtins) |*b| {
        if (std.mem.eql(u8, b.name, name)) return b;
    }
    return null;
}

pub fn isBuiltin(name: []const u8) bool {
    return lookup(name) != null;
}

/// Locate an executable on PATH. Returns full path or null.
pub fn resolveBinary(
    io: std.Io,
    allocator: std.mem.Allocator,
    envs: *std.process.Environ.Map,
    arg: []const u8,
) !?[]const u8 {
    if (std.mem.containsAtLeast(u8, arg, 1, "/")) {
        const path = try resolvePath(allocator, io, arg);
        const isExe = try openAndCheckIfExec(io, path);
        if (!isExe) {
            return error.PermissionDenied;
        }
        return path;
    }

    const path = envs.get("PATH") orelse return null;

    var it = std.mem.splitScalar(u8, path, ':');
    while (it.next()) |dir| {
        const exec_path = std.fmt.allocPrint(allocator, "{s}/{s}", .{ dir, arg }) catch continue;
        const isExe = openAndCheckIfExec(io, exec_path) catch continue;
        if (!isExe) {
            return error.PermissionDenied;
        }
        return exec_path;
    }

    // no command found
    return null;
}

fn resolvePath(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]const u8 {
    if (std.fs.path.isAbsolute(path)) return path;
    return std.Io.Dir.cwd().realPathFileAlloc(io, path, allocator);
}

fn openAndCheckIfExec(io: std.Io, exec_path: []const u8) !bool {
    const f = try std.Io.Dir.openFileAbsolute(io, exec_path, .{});
    defer f.close(io);
    const st = try f.stat(io);
    return st.permissions.toMode() & 0o111 != 0;
    // if (st.permissions.toMode() & 0o111 != 0) {
    //     return exec_path; // full path, not just the dir
    // }
}
