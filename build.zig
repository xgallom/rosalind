const std = @import("std");

const ExeConfig = struct {
    task: []const u8,
    root_source_file: []const u8,
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const exe_configs = [_]ExeConfig{
        .{ .task = "01", .root_source_file = "src/task_01.zig" },
        .{ .task = "02", .root_source_file = "src/task_02.zig" },
        .{ .task = "03", .root_source_file = "src/task_03.zig" },
        .{ .task = "04", .root_source_file = "src/task_04.zig" },
        .{ .task = "05", .root_source_file = "src/task_05.zig" },
        .{ .task = "06", .root_source_file = "src/task_06.zig" },
        .{ .task = "07", .root_source_file = "src/task_07.zig" },
        .{ .task = "08", .root_source_file = "src/task_08.zig" },
        .{ .task = "09", .root_source_file = "src/task_09.zig" },
        .{ .task = "10", .root_source_file = "src/task_10.zig" },
        .{ .task = "11", .root_source_file = "src/task_11.zig" },
        .{ .task = "12", .root_source_file = "src/task_12.zig" },
        .{ .task = "13", .root_source_file = "src/task_13.zig" },
        .{ .task = "14", .root_source_file = "src/task_14.zig" },
        .{ .task = "15", .root_source_file = "src/task_15.zig" },
        .{ .task = "16", .root_source_file = "src/task_16.zig" },
        .{ .task = "17", .root_source_file = "src/task_17.zig" },
        .{ .task = "18", .root_source_file = "src/task_18.zig" },
        .{ .task = "19", .root_source_file = "src/task_19.zig" },
    };

    const ros = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const run_all_step = b.step("run", "Run all rosalind tasks");
    var run_last_step: ?*std.Build.Step = null;
    for (exe_configs[0..]) |exe_config| {
        const name = b.fmt("rosalind-{s}", .{exe_config.task});
        const exe = b.addExecutable(.{
            .name = name,
            .root_module = b.addModule(name, .{
                .root_source_file = b.path(exe_config.root_source_file),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{ .name = "ros", .module = ros },
                },
            }),
        });

        const install_exe = b.addInstallArtifact(exe, .{});
        b.getInstallStep().dependOn(&install_exe.step);

        const run_cmd = b.addRunArtifact(exe);
        run_cmd.step.dependOn(&install_exe.step);
        run_cmd.addPassthruArgs();

        const run_step = b.step(
            b.fmt("run-{s}", .{exe_config.task}),
            b.fmt("Run rosalind task {s}", .{exe_config.task}),
        );
        run_step.dependOn(&run_cmd.step);

        const run_all_cmd = b.addRunArtifact(exe);
        run_all_cmd.step.dependOn(&install_exe.step);
        if (run_last_step) |step| run_all_cmd.step.dependOn(step);
        run_last_step = &run_all_cmd.step;
    }
    run_all_step.dependOn(run_last_step.?);

    const ros_tests = b.addTest(.{ .root_module = ros });
    const run_ros_tests = b.addRunArtifact(ros_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_ros_tests.step);
}
