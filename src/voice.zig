//! Parrot's voice: the speech service (Dazzle's sys.speech) says what is
//! typed, and it is played, with how loud it is at each moment for the
//! parrot's beak.

const std = @import("std");
const sys = @import("sys");
const audio = @import("audio");
const speech = sys.speech;

const print = sys.print;

pub const Voice = struct {
    gpa: std.mem.Allocator,
    /// The service's socket.
    socket_path: []const u8 = speech.socket_path,
    /// The voice for the system's language, or null for the service's own
    /// (English).
    voice: ?[]const u8 = null,
    client: ?speech.Client = null,
    /// What is being said, as a WAV: its samples as they come, then the
    /// header, when they have all come, and it is played.
    wav: std.ArrayList(u8) = .empty,
    /// A "say" has been sent, and its audio is coming.
    hearing: bool = false,
    /// Earlier "say"s, stopped by a later one, whose "done" is still to
    /// come (what comes before it is theirs).
    stale: u32 = 0,
    player: ?audio.Player = null,
    /// How loud it is now, 0 to 1.
    level: f32 = 0,
    /// The service could not be reached, the last time it was tried.
    mute: bool = false,

    pub fn deinit(v: *Voice) void {
        v.stopPlaying();
        if (v.client) |*c| c.close();
        v.wav.deinit(v.gpa);
    }

    /// What wakes it (see `service`), if anything.
    pub fn fd(v: *const Voice) ?std.os.linux.fd_t {
        return if (v.client) |c| c.fd else null;
    }

    /// Says `text`, stopping what was being said.
    pub fn say(v: *Voice, text: []const u8) void {
        v.stopPlaying();
        const c = v.connected() orelse return;
        c.say(text) catch |err| return v.lost(err);
        if (v.hearing) v.stale += 1;
        v.hearing = true;
        v.wav.clearRetainingCapacity();
        v.wav.appendNTimes(v.gpa, 0, 44) catch {};
    }

    /// Takes what the service has said, and plays it once it is all there.
    /// Returns whether anything changed.
    pub fn service(v: *Voice) bool {
        const c = if (v.client) |*c| c else return false;
        var samples: [1024]i16 = undefined;
        var changed = false;
        while (true) {
            const event = c.next(&samples) catch |err| {
                v.lost(err);
                return true;
            } orelse return changed;
            switch (event) {
                .audio => |got| if (v.hearing and v.stale == 0) {
                    for (got) |s| v.wav.appendSlice(v.gpa, &std.mem.toBytes(std.mem.nativeToLittle(i16, s))) catch {};
                },
                .done => if (v.stale > 0) {
                    v.stale -= 1;
                } else if (v.hearing) {
                    v.hearing = false;
                    v.play();
                    changed = true;
                },
                .ok, .unavailable => {},
            }
        }
    }

    /// Plays on, and follows how loud it is. Returns how long until it
    /// wants to be stepped again, or null when it is quiet.
    pub fn step(v: *Voice, now_ns: u64) ?u64 {
        const p = if (v.player) |*p| p else {
            v.level = 0;
            return null;
        };
        const wait_ms = p.step(@intCast(now_ns));
        v.level = loudness(v.wav.items[44..], p.current_frame);
        if (wait_ms == null) {
            v.stopPlaying();
            return null;
        }
        return @as(u64, wait_ms.?) * std.time.ns_per_ms;
    }

    fn play(v: *Voice) void {
        const frames: u32 = @intCast((v.wav.items.len - 44) / 2);
        if (frames == 0) return;
        audio.wav.writePcm16Header(v.wav.items[0..44], speech.sample_rate, 1, frames);
        v.player = audio.Player.openMemory(v.wav.items);
    }

    fn stopPlaying(v: *Voice) void {
        if (v.player) |*p| p.close();
        v.player = null;
        v.level = 0;
    }

    /// The service, connected to (in the system's language) if it is not
    /// already; null if it cannot be reached.
    fn connected(v: *Voice) ?*speech.Client {
        if (v.client == null) {
            var c = speech.Client.connectTo(v.socket_path) catch |err| {
                print("parrot: cannot reach the speech service ({s})\n", .{@errorName(err)});
                v.mute = true;
                return null;
            };
            if (v.voice) |name| c.language(name) catch {};
            v.client = c;
            v.mute = false;
        }
        return &v.client.?;
    }

    fn lost(v: *Voice, err: anyerror) void {
        print("parrot: lost the speech service ({s})\n", .{@errorName(err)});
        if (v.client) |*c| c.close();
        v.client = null;
        v.hearing = false;
        v.stale = 0;
        v.mute = true;
    }
};

/// How loud the samples (16 bit little endian) are about `frame`, 0 to 1.
fn loudness(samples: []const u8, frame: u64) f32 {
    const n = samples.len / 2;
    const window = 512;
    const start: usize = @intCast(@min(frame, n));
    const end = @min(start + window, n);
    if (end == start) return 0;
    var sum: f32 = 0;
    for (start..end) |i| {
        const s: f32 = @floatFromInt(std.mem.readInt(i16, samples[2 * i ..][0..2], .little));
        sum += s * s;
    }
    const rms = @sqrt(sum / @as(f32, @floatFromInt(end - start)));
    // Speech is rarely much louder than this.
    return std.math.clamp(rms / 5000, 0, 1);
}

test "loudness" {
    var quiet: [1024 * 2]u8 = @splat(0);
    try std.testing.expectEqual(@as(f32, 0), loudness(&quiet, 0));
    var loud: [1024 * 2]u8 = undefined;
    for (0..1024) |i| std.mem.writeInt(i16, loud[2 * i ..][0..2], if (i % 2 == 0) 10000 else -10000, .little);
    try std.testing.expectEqual(@as(f32, 1), loudness(&loud, 0));
    try std.testing.expectEqual(@as(f32, 0), loudness(&loud, 5000));
}
