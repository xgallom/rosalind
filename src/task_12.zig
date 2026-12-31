//!
//! https://rosalind.info/problems/grph/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const fatal = std.process.fatal;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");

const task = "12";
const Data = ros.FASTA;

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
    try readFile(file_name, io, gpa, aa, &data);
    const t_start = std.Io.Timestamp.now(io, .awake);

    for (data.items) |item| if (!ros.dnaValidate(item.data)) fatal("Invalid DNA code: {s}", .{item.data});
    data.sort(.asc);
    const dna = try data.data(gpa);
    defer gpa.free(dna);
    var edges: ros.MatrixTV(u32, 2) = try .init(gpa, @intCast(dna.len * dna.len), 2);
    defer edges.deinit(gpa);
    const count = ros.overlap.map(&edges, dna, 3, ros.overlap.exact);
    log.info("Overlap Graph:\n{f}", .{OutFormat{
        .data = data,
        .edges = &edges,
        .count = count,
    }});

    const t_end = std.Io.Timestamp.now(io, .awake);
    log.info("Run took {f}", .{t_start.durationTo(t_end)});
}

fn readFile(file_name: []const u8, io: std.Io, gpa: Allocator, aa: Allocator, data: *Data) !void {
    var file = try std.Io.Dir.cwd().openFile(io, file_name, .{});
    defer file.close(io);

    var i: Data.Inserter = try .initCapacity(gpa, 10);
    defer i.deinit(gpa);

    var buf: [1 << 14]u8 = undefined;
    var reader = file.reader(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        try i.ensureCapacity(gpa);
        try i.decode(gpa, aa, line);
    }
    data.* = try i.finish(gpa, aa);
}

const OutFormat = struct {
    data: ros.FASTA,
    edges: *const ros.MatrixTV(u32, 2),
    count: u32,

    pub fn format(self: @This(), writer: *std.Io.Writer) std.Io.Writer.Error!void {
        for (0..self.count) |row| {
            const edge = self.edges.row(row);
            try writer.print("{s} {s}\n", .{ self.data.items[edge[0]].label, self.data.items[edge[1]].label });
        }
    }
};
