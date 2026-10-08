const std = @import("std");
pub fn type_command(arg: []const u8, io: std.Io, allocator: std.mem.Allocator, envs: *std.process.Environ.Map, stdout: *std.Io.File.Writer) !void {

    // find builtins
    const found_builtin = find_builtin(arg);
    if (found_builtin) {
        try stdout.interface.print("{s} is a shell builtin\n", .{arg});
        return;
    }

    // find executables
    if (resolveBinary(io, allocator, envs, arg)) |full_path| {
        try stdout.interface.print("{s} is {s}\n", .{ arg, full_path });
        return;
    }

    try stdout.interface.print("{s}: not found\n", .{arg});
}

pub fn resolveBinary(
    io: std.Io,
    allocator: std.mem.Allocator,
    envs: *std.process.Environ.Map,
    arg: []const u8,
) ?[]const u8 {
    const path = envs.get("PATH") orelse return null;

    var it = std.mem.splitScalar(u8, path, ':');
    while (it.next()) |dir| {
        const exec_path = std.fmt.allocPrint(allocator, "{s}/{s}", .{ dir, arg }) catch continue;

        const file = std.Io.Dir.openFileAbsolute(io, exec_path, .{}) catch null;
        const f = file orelse continue;

        defer f.close(io);

        const st = f.stat(io) catch continue;
        if (st.permissions.toMode() & 0o111 != 0) {
            return exec_path; // full path, not just the dir
        }
        // exists but not executable — keep searching later dirs
    }
    return null;
}

pub fn find_builtin(command: []const u8) bool {
    const builtins = &[_][]const u8{ "type", "echo", "exit", "pwd" };
    for (builtins) |item| {
        if (std.mem.eql(u8, item, command)) {
            return true;
        }
    }
    return false;
}
