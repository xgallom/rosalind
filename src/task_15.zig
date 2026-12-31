//!
//! https://rosalind.info/problems/lia/
//!
// SPDX-License-Identifier: LicenseRef-MITNC-1.1
// Rights-Reserved: TDM reserved under EU 2019/790 Art. 4(3), subject to LICENSE

const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;
const log = std.log;

const ros = @import("ros");
const Allele = ros.Allele;
const Genotype = ros.Genotype;

const task = "15";
const max_steps = 7;
const offspring_count = 2;

const Data = struct {
    steps: u64 = 0,
    min_count: u64 = 0,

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

    assert(data.steps <= max_steps);
    const pg = Genotype.Cross.fromGenotypes(.{ .dom, .het }).probabilities().get(.het);
    assert(Genotype.Cross.fromGenotypes(.{ .het, .het }).probabilities().get(.het) == pg);
    assert(Genotype.Cross.fromGenotypes(.{ .rec, .het }).probabilities().get(.het) == pg);
    const pab = pg * pg;
    const pnab = 1 - pab;
    const count = try std.math.powi(u64, offspring_count, data.steps);
    assert(data.min_count <= count);
    var sum: f64 = 0;
    for (0..data.min_count) |x| {
        sum += @as(f64, @floatFromInt(try ros.binomialCoefficient(u64, count, x))) *
            std.math.pow(f64, pab, @floatFromInt(x)) *
            std.math.pow(f64, pnab, @floatFromInt(count - x));
    }
    const result = 1 - sum;
    log.info("Dominant offspring count: {}", .{result});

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
        assert(data.steps == 0 and data.min_count == 0);
        const items = try ros.fmt.parseInts(u64, 2, line);
        data.steps = items[0];
        data.min_count = items[1];
    }
}
