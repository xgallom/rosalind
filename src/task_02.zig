//!
//! https://rosalind.info/problems/rna/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "02";
const Data = std.ArrayList(u8);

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
    defer data.deinit(gpa);
    try readFile(file_name, io, gpa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    if (!ros.dnaValidate(data.items)) fatal("Invalid DNA code: {s}", .{data.items});
    const rna = try gpa.alloc(u8, data.items.len);
    defer gpa.free(rna);
    ros.rnaFromDna(rna, data.items);
    if (!ros.rnaValidate(rna)) fatal("Invalid RNA code: {s}", .{data.items});
    log.info("RNA: {s}", .{rna});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, data: *Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var buf: [1024]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        try data.appendSlice(gpa, line);
    }
}
