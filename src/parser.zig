const std = @import("std");
const redirect = @import("redirect.zig");
const tokenizer = @import("tokenize.zig");

pub const Command = struct {
    name: []const u8,
    args: [][]const u8,
    out: ?redirect.Redirection = null,
    err: ?redirect.Redirection = null,
    isBackground: bool = false,
};

pub const ParseResult = union(enum) {
    empty,
    command: Command,
    failure: struct {
        name: []const u8,
        err: anyerror,
    },
};

pub fn parseLine(allocator: std.mem.Allocator, line: []const u8) !ParseResult {
    var it = std.mem.tokenizeScalar(u8, line, ' ');
    const name = it.next() orelse return .empty;
    const rest = it.rest();
    var tokens = try tokenizer.tokenize(allocator, rest);

    var isBg = false;
    if (tokens.len > 0 and std.mem.endsWith(u8, tokens[tokens.len - 1], "&")) {
        isBg = true;
        tokens = tokens[0 .. tokens.len - 1];
    }

    const parsed = redirect.parseRedirects(allocator, tokens) catch |e| switch (e) {
        error.MissingArgument => return .{ .failure = .{ .name = name, .err = e } },
        else => return e,
    };

    return .{ .command = .{
        .name = name,
        .args = parsed.args,
        .out = parsed.out,
        .err = parsed.err,
        .isBackground = isBg,
    } };
}
