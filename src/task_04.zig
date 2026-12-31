//!
//! https://rosalind.info/problems/fib/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "04";
const Data = struct {
    n: u64 = 0,
    k: u64 = 0,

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
    try readFile(file_name, io, gpa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    var prev: u128 = 0;
    var curr: u128 = 1;
    for (1..data.n) |_| {
        const next = curr + prev * data.k;
        prev = curr;
        curr = next;
    }
    log.info("Result: {}", .{curr});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, data: *Data) !void {
    _ = gpa;
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1024]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        assert(data.n == 0 and data.k == 0);
        const items = try ros.fmt.parseInts(u64, 2, line);
        data.n = items[0];
        data.k = items[1];
    }
}
