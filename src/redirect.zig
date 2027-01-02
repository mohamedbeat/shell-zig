const std = @import("std");

const Fd = enum { out, err };
pub const Redirection = struct {
    append: bool,
    path: []const u8,
};

pub const ParsedCommand = struct {
    args: [][]const u8,
    out: ?Redirection,
    err: ?Redirection,
};

pub fn parseRedirects(allocator: std.mem.Allocator, tokens: [][]const u8) !ParsedCommand {
    var args: std.ArrayList([]const u8) = .empty;
    var out: ?Redirection = null;
    var err: ?Redirection = null;
    var i: usize = 0;

    while (i < tokens.len) : (i += 1) {
        if (parseOp(tokens[i])) |op| {
            if (i + 1 == tokens.len) return error.MissingArgument; // syntax error: no path provided
            switch (op.fd) {
                Fd.out => {
                    out = Redirection{
                        .append = op.append,
                        .path = tokens[i + 1],
                    };
                },
                Fd.err => {
                    err = Redirection{
                        .append = op.append,
                        .path = tokens[i + 1],
                    };
                },
            }
            i += 1;
        } else {
            try args.append(allocator, tokens[i]);
        }
    }

    return .{ .args = args.items, .out = out, .err = err };
}

fn parseOp(tok: []const u8) ?struct { fd: Fd, append: bool } {
    if (std.mem.eql(u8, tok, ">") or std.mem.eql(u8, tok, "1>")) {
        return .{
            .fd = Fd.out,
            .append = false,
        };
    }

    if (std.mem.eql(u8, tok, "2>")) {
        return .{
            .fd = Fd.err,
            .append = false,
        };
    }

    if (std.mem.eql(u8, tok, ">>") or std.mem.eql(u8, tok, "1>>")) {
        return .{
            .fd = Fd.out,
            .append = true,
        };
    }

    if (std.mem.eql(u8, tok, "2>>")) {
        return .{
            .fd = Fd.err,
            .append = true,
        };
    }

    return null;
}

pub fn open(io: std.Io, r: Redirection) !std.Io.File {
    const f = try std.Io.Dir.cwd().createFile(io, r.path, .{
        .truncate = !r.append,
    });

    if (r.append) {
        // Streaming mode: seekTo performs a real lseek on the fd. A positional
        // writer only advances its own cached pos, so the fd would stay at 0
        // and every ">>" write would overwrite the file from the start.
        var w = f.writerStreaming(io, &.{});
        const st = try f.stat(io);
        try w.seekTo(st.size);
    }
    return f;
}
