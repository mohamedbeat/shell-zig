const std = @import("std");

pub fn main(init: std.process.Init) !void {
    while (true) {
        var stdout = std.Io.File.stdout().writer(init.io, &.{});
        try stdout.interface.print("$ ", .{});

        var stdin_buf: [4096]u8 = undefined;
        var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buf);
        const command = try stdin.interface.takeDelimiter('\n');

        if (std.mem.eql(u8, command.?, "exit")) {
            break;
        }

        if (std.mem.startsWith(u8, command.?, "echo ")) {
            try stdout.interface.print("{s}\n", .{command.?[5..]});
        } else {
            try stdout.interface.print("{s}: command not found\n", .{command.?});
        }
    }
}
