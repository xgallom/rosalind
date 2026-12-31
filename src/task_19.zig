//!
//! https://rosalind.info/problems/orf/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "19";
const max_len = 7;
const Data = struct {
    n: u8 = 0,

    const empty: @This() = .{};
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const aa = init.arena.allocator();
    const args = try init.minimal.args.toSlice(aa);

    var file_name: []const u8 = undefined;
    if (args.len > 1) {
        file_name = try std.fmt.allocPrint(aa, "data/{s}.txt", .{args[1]});
    } else {
        file_name = try std.fmt.allocPrint(aa, "data/task_{s}.txt", .{task});
    }

    log.info("Rosalind task {s}", .{task});
    for (args[1..], 1..) |arg, n| log.info("arg {}: {s}", .{ n, arg });

    var data: Data = .empty;
    try readFile(file_name, io, gpa, aa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    assert(data.n <= max_len);
    var buf: [max_len]u8 = undefined;
    for (&buf, 0..) |*o, n| o.* = @intCast(n + 1);
    const results = try gpa.alloc([max_len]u8, ros.factorialComptime(max_len));
    defer gpa.free(results);
    results[0] = buf;
    var len: usize = 1;
    while (ros.nextPermutation(u8, buf[0..data.n], std.math.order)) {
        results[len] = buf;
        len += 1;
    }
    assert(len == ros.factorial(data.n));
    log.info("Permutations:\n{f}", .{OutFormat{ .results = results[0..len], .item_len = data.n }});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, aa: Allocator, data: *Data) !void {
    _ = gpa;
    _ = aa;
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1 << 14]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        assert(data.n == 0);
        data.n = try std.fmt.parseInt(u8, line, 10);
    }
}

const OutFormat = struct {
    results: []const [max_len]u8,
    item_len: usize,

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("{}\n", .{self.results.len});
        for (self.results) |result| {
            for (result[0..self.item_len]) |item| try writer.print("{} ", .{item});
            try writer.writeByte('\n');
        }
    }
};
