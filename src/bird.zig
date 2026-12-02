//! The parrot, as shapes: a cartoon parrot perched on a branch, facing
//! out, with big eyes that blink and a beak that opens as it talks. It
//! draws with any pen (see `draw`): kete's canvas in the window, SVG for
//! its icon.

const std = @import("std");

pub const Point = [2]f32;

/// Its size, in the units it is drawn in (scaled to fit where it goes).
pub const width = 200;
pub const height = 240;

/// How it is at a moment.
pub const Pose = struct {
    /// How open its beak is, 0 to 1.
    beak: f32 = 0,
    /// How open its eyes are, 0 (shut) to 1.
    eyes: f32 = 1,
    /// How far its wings are raised (radians).
    wings: f32 = 0.06,
    /// How far it is moved down (negative: up), breathing.
    bob: f32 = 0,
    /// How far its head is tilted (radians, clockwise).
    tilt: f32 = 0,
};

/// Its colours (0xAARRGGBB).
const green = 0xff4cc26a;
const green_dark = 0xff2e9e55;
const tummy = 0xffffe27a;
const tummy_mark = 0xfff5c94a;
const blue = 0xff3a9ad9;
const red = 0xffef4f4f;
const orange = 0xffff9f43;
const yellow = 0xffffd23f;
const beak_top = 0xffffb02e;
const beak_bottom = 0xffe8901a;
const mouth = 0xff7a2f3b;
const tongue = 0xffff7aa2;
const feet = 0xffff9f43;
const branch = 0xff9c6b4e;
const branch_dark = 0xff7a5038;
const leaf = 0xff6fcf6f;
const eye_white = 0xffffffff;
const pupil = 0xff2b2b3a;
const cheek = 0xffffa3b8;

/// Draws it with `pen`, which has
///
///     fill(points: []const Point, color: u32)          a polygon
///     circle(center: Point, radius: f32, color: u32)
///     line(points: []const Point, width: f32, color: u32)
///
/// in the units above.
pub fn draw(pen: anytype, pose: Pose) void {
    const body: Place = .{ .offset = .{ 0, pose.bob } };
    // The head turns about its neck, and moves with the body.
    const head: Place = .{ .pivot = .{ 100, 120 }, .angle = pose.tilt, .offset = .{ 0, pose.bob } };
    var buf: [ring]Point = undefined;

    // The tail, behind the branch.
    pen.fill(body.ellipse(&buf, .{ 90, 218 }, 7, 18, 0.25), blue);
    pen.fill(body.ellipse(&buf, .{ 110, 218 }, 7, 18, -0.25), blue);
    pen.fill(body.ellipse(&buf, .{ 100, 219 }, 7, 19, 0), red);

    // The branch, with a leaf.
    pen.fill(&.{ .{ 24, 210 }, .{ 176, 210 }, .{ 176, 222 }, .{ 24, 222 } }, branch);
    pen.circle(.{ 24, 216 }, 6, branch);
    pen.circle(.{ 176, 216 }, 6, branch);
    pen.line(&.{ .{ 40, 219 }, .{ 70, 218 } }, 2, branch_dark);
    pen.line(&.{ .{ 130, 219 }, .{ 160, 218 } }, 2, branch_dark);
    pen.fill(ellipseAt(&buf, .{ 162, 204 }, 5, 10, 0.9), leaf);

    // The body: round, with a yellow tummy and a few soft feathers on it.
    pen.fill(body.ellipse(&buf, .{ 100, 160 }, 44, 52, 0), green);
    pen.fill(body.ellipse(&buf, .{ 100, 172 }, 30, 36, 0), tummy);
    for ([_]Point{ .{ 92, 162 }, .{ 108, 162 }, .{ 100, 176 }, .{ 92, 190 }, .{ 108, 190 } }) |c|
        pen.line(arc(&buf, body.at(c), 5, 0.3, 2.84), 2, tummy_mark);

    // The feet, holding the branch (they stay on it).
    for ([_]f32{ 86, 114 }) |x| {
        for ([_]f32{ -6, 0, 6 }) |dx| pen.fill(ellipseAt(&buf, .{ x + dx, 211 }, 4, 6, dx * 0.06), feet);
    }

    // The wings, from the shoulders, flapping as it talks.
    wing(pen, .{ 60, 128 }, pose.wings, 1);
    wing(pen, .{ 140, 128 }, -pose.wings, -1);

    // The crest: three soft feathers.
    for ([_]f32{ -0.5, 0, 0.5 }, [_]u32{ orange, red, yellow }) |a, color| {
        const base: Point = .{ 100, 42 };
        const c = add(base, rotate(.{ 0, -14 }, a));
        pen.fill(head.ellipse(&buf, c, 8, 18, a), color);
    }

    // The head: big and round, with rosy cheeks.
    pen.fill(head.ellipse(&buf, .{ 100, 78 }, 44, 42, 0), green);
    pen.fill(head.ellipse(&buf, .{ 68, 98 }, 9, 5.5, 0), cheek);
    pen.fill(head.ellipse(&buf, .{ 132, 98 }, 9, 5.5, 0), cheek);

    // The eyes: big and shiny, looking out; shut, a happy curve.
    for ([_]Point{ .{ 81, 72 }, .{ 119, 72 } }) |e| {
        if (pose.eyes < 0.2) {
            pen.line(head.points(&buf, arc(&buf, e, 9, 0.35, 2.79)), 3, pupil);
            continue;
        }
        pen.fill(head.ellipse(&buf, e, 13, 14 * pose.eyes, 0), eye_white);
        const p = add(e, .{ 0, 2 * pose.eyes });
        pen.fill(head.ellipse(&buf, p, 9, 10 * pose.eyes, 0), pupil);
        pen.circle(head.at(add(p, .{ -3.5, -4 * pose.eyes })), 3.2, eye_white);
        pen.circle(head.at(add(p, .{ 3, 3.5 * pose.eyes })), 1.5, eye_white);
    }

    // The beak: hooked; the lower half drops open, showing the mouth and
    // tongue.
    const open = 16 * std.math.clamp(pose.beak, 0, 1);
    pen.fill(head.points(&buf, &.{ .{ 89, 95 }, .{ 111, 95 }, .{ 107, 104 + open }, .{ 93, 104 + open } }), mouth);
    if (open > 3) pen.fill(head.ellipse(&buf, .{ 100, 101 + open }, 6, @min(open / 3, 4), 0), tongue);
    pen.fill(head.points(&buf, &.{
        .{ 91, 99 + open },  .{ 109, 99 + open }, .{ 107, 105 + open },
        .{ 103, 109 + open }, .{ 100, 110 + open }, .{ 97, 109 + open }, .{ 93, 105 + open },
    }), beak_bottom);
    pen.fill(head.points(&buf, &.{
        .{ 86, 92 },   .{ 89, 87 },   .{ 95, 85 },  .{ 105, 85 },  .{ 111, 87 }, .{ 114, 92 },
        .{ 113, 98 },  .{ 108, 104 }, .{ 103, 108 }, .{ 100, 110 }, .{ 97, 108 }, .{ 92, 104 },
        .{ 87, 98 },
    }), beak_top);
}

/// A wing hanging from `shoulder`, turned out by `angle`; `side` is 1 on
/// its right (the left of the picture), -1 on its left.
fn wing(pen: anytype, shoulder: Point, angle: f32, side: f32) void {
    const w: Place = .{ .pivot = shoulder, .angle = angle };
    var buf: [ring]Point = undefined;
    const x = shoulder[0];
    const y = shoulder[1];
    pen.fill(w.ellipse(&buf, .{ x - 6 * side, y + 34 }, 16, 40, 0.12 * side), green_dark);
    // Its long feathers' tips: blue, scalloped.
    for ([_]f32{ -6, 0, 6 }, [_]f32{ 0, 4, 0 }) |dx, dy|
        pen.fill(w.ellipse(&buf, .{ x - (8 + dx) * side, y + 58 + dy }, 7, 13, 0.15 * side), blue);
}

/// Points along a circle's arc about `center` (from `from` to `to`
/// radians, clockwise from the right): a smile, below it.
fn arc(out: *[ring]Point, center: Point, r: f32, from: f32, to: f32) []const Point {
    const n = 12;
    for (out[0..n], 0..) |*p, i| {
        const t = from + (to - from) * @as(f32, @floatFromInt(i)) / (n - 1);
        p.* = add(center, .{ r * @cos(t), r * @sin(t) });
    }
    return out[0..n];
}

/// The points in an ellipse's outline.
const ring = 36;

/// Where shapes go: turned by `angle` about `pivot`, then moved by
/// `offset`.
const Place = struct {
    pivot: Point = .{ 0, 0 },
    angle: f32 = 0,
    offset: Point = .{ 0, 0 },

    fn at(pl: Place, p: Point) Point {
        return add(add(rotate(sub(p, pl.pivot), pl.angle), pl.pivot), pl.offset);
    }

    fn points(pl: Place, out: []Point, ps: []const Point) []const Point {
        for (out[0..ps.len], ps) |*o, p| o.* = pl.at(p);
        return out[0..ps.len];
    }

    fn ellipse(pl: Place, out: *[ring]Point, center: Point, rx: f32, ry: f32, angle: f32) []const Point {
        _ = ellipseAt(out, center, rx, ry, angle);
        for (out) |*p| p.* = pl.at(p.*);
        return out;
    }
};

/// An ellipse centred on `center`, turned by `angle`.
fn ellipseAt(out: *[ring]Point, center: Point, rx: f32, ry: f32, angle: f32) []const Point {
    for (out, 0..) |*p, i| {
        const t = std.math.tau * @as(f32, @floatFromInt(i)) / ring;
        p.* = add(center, rotate(.{ rx * @cos(t), ry * @sin(t) }, angle));
    }
    return out;
}

fn add(a: Point, b: Point) Point {
    return .{ a[0] + b[0], a[1] + b[1] };
}

fn sub(a: Point, b: Point) Point {
    return .{ a[0] - b[0], a[1] - b[1] };
}

/// `p` turned clockwise (on the screen) by `angle` about the origin.
fn rotate(p: Point, angle: f32) Point {
    const c = @cos(angle);
    const s = @sin(angle);
    return .{ c * p[0] - s * p[1], s * p[0] + c * p[1] };
}

/// How it moves by itself, at `t` seconds, talking as loud as `level`
/// (0 to 1): breathing, blinking, its wings and head moving as it talks.
pub fn poseAt(t: f32, level: f32) Pose {
    // A blink every few seconds.
    const since_blink = @mod(t, 3.7);
    const blink = if (since_blink < 0.16) @abs(since_blink / 0.08 - 1) else 1;
    return .{
        .beak = level,
        .eyes = blink,
        .wings = 0.06 + 0.04 * @sin(t * 1.3) + level * 0.35 * (0.5 + 0.5 * @sin(t * 16)),
        .bob = 1.5 * @sin(t * 2.1),
        .tilt = 0.05 * @sin(t * 0.7) + level * 0.08 * @sin(t * 9),
    };
}

test "it draws within its bounds" {
    const Bounds = struct {
        lo: Point = .{ std.math.inf(f32), std.math.inf(f32) },
        hi: Point = .{ -std.math.inf(f32), -std.math.inf(f32) },
        fn take(b: *@This(), p: Point, r: f32) void {
            b.lo = .{ @min(b.lo[0], p[0] - r), @min(b.lo[1], p[1] - r) };
            b.hi = .{ @max(b.hi[0], p[0] + r), @max(b.hi[1], p[1] + r) };
        }
        pub fn fill(b: *@This(), ps: []const Point, _: u32) void {
            for (ps) |p| b.take(p, 0);
        }
        pub fn circle(b: *@This(), c: Point, r: f32, _: u32) void {
            b.take(c, r);
        }
        pub fn line(b: *@This(), ps: []const Point, w: f32, _: u32) void {
            for (ps) |p| b.take(p, w / 2);
        }
    };
    for ([_]f32{ 0, 0.5, 1 }) |level| {
        var t: f32 = 0;
        while (t < 8) : (t += 0.05) {
            var b: Bounds = .{};
            draw(&b, poseAt(t, level));
            try std.testing.expect(b.lo[0] >= 0 and b.lo[1] >= 0 and b.hi[0] <= width and b.hi[1] <= height);
        }
    }
}
