//! A zig builder step that merges static libraries into a single archive.
const MergeStaticLibStep = @This();

const std = @import("std");
const Step = std.Build.Step;
const RunStep = std.Build.Step.Run;
const LazyPath = std.Build.LazyPath;

pub const Options = struct {
    /// The name of this step.
    name: []const u8,

    /// The filename (not the path) of the file to create.
    out_name: []const u8,

    /// Library files (.a) to merge.
    sources: []LazyPath,
};

step: *Step,
output: LazyPath,

pub fn create(b: *std.Build, opts: Options) *MergeStaticLibStep {
    const self = b.allocator.create(MergeStaticLibStep) catch @panic("OOM");

    const run_step = RunStep.create(b, b.fmt("merge static lib {s}", .{opts.name}));
    run_step.addArgs(&.{ "sh", "-eu", "-c" });
    run_step.addArg(
        \\out="$0"
        \\base="$1"
        \\shift
        \\mkdir -p "$(dirname "$out")"
        \\work="$out.objects"
        \\rm -rf "$work"
        \\mkdir -p "$work"
        \\flat="$work/flat"
        \\mkdir -p "$flat"
        \\idx=0
        \\cp "$base" "$out"
        \\chmod u+rw "$out"
        \\for lib in "$@"; do
        \\  case "$lib" in
        \\    /*) lib_abs="$lib" ;;
        \\    *) lib_abs="$(pwd)/$lib" ;;
        \\  esac
        \\  idx=$((idx + 1))
        \\  dir="$work/$idx"
        \\  mkdir -p "$dir"
        \\  (cd "$dir" && ar -x "$lib_abs")
        \\  chmod u+rw "$dir"/*.o 2>/dev/null || true
        \\  for obj in "$dir"/*.o; do
        \\    [ -e "$obj" ] || continue
        \\    flat_obj="$flat/${idx}_$(basename "$obj")"
        \\    cp "$obj" "$flat_obj"
        \\  done
        \\done
        \\find "$flat" -name '*.o' -print0 | xargs -0 ar -q "$out"
        \\ranlib "$out"
        \\test -f "$out"
    );
    const output = run_step.addOutputFileArg(opts.out_name);
    for (opts.sources) |source| run_step.addFileArg(source);

    self.* = .{
        .step = &run_step.step,
        .output = output,
    };

    return self;
}
