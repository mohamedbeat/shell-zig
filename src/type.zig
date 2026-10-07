const std = @import("std");
pub fn type_command(arg: []const u8, io: std.Io, allocator: std.mem.Allocator, envs: *std.process.Environ.Map, stdout: *std.Io.File.Writer) !void {

    // find builtins
    const found_builtin = find_builtin(arg);
    if (found_builtin) {
        try stdout.interface.print("{s} is a shell builtin\n", .{arg});
        return;
    }

    // find executables later
    const path = envs.get("PATH") orelse {
        try stdout.interface.print("PATH is not set\n", .{});
        return;
    };
    var found_path: ?[]const u8 = null;
    var paths = std.mem.splitScalar(u8, path, ':');
    while (paths.next()) |p| {
        const exec_path = std.fmt.allocPrint(allocator, "{s}/{s}", .{ p, arg }) catch {
            try stdout.interface.print("Cannot allocate memory for string formating\n", .{});
            continue;
        };
        const file = std.Io.Dir.openFileAbsolute(io, exec_path, .{}) catch null;

        if (file) |f| {
            defer f.close(io);

            const stats = file.?.stat(io) catch {
                continue;
            };

            if (stats.permissions.toMode() & 0o111 != 0) {
                found_path = p;
                break;
            }
        }
    }

    if (found_path != null) {
        try stdout.interface.print("{s} is {s}/{s}\n", .{ arg, found_path.?, arg });
    } else {
        try stdout.interface.print("{s}: not found\n", .{arg});
    }
}

pub fn find_builtin(command: []const u8) bool {
    const builtins = &[_][]const u8{ "type", "echo", "exit" };
    for (builtins) |item| {
        if (std.mem.eql(u8, item, command)) {
            return true;
        }
    }
    return false;
}
