/// Load and save application preferences.
pub const Preferences = @This();

pub const settings_file = "settings.txt";

gpa: Allocator,
io: std.Io,
config: *const engine.Config,

accessibility: bool,
theme: []const u8,
size: Scale,
use_koine: bool,
show_strongs: bool,
uk_order: bool,
present: bool,
future: bool,
imperfect: bool,
perfect: bool,
pluperfect: bool,
aorist: bool,
mi: bool,
indicative: bool,
imperative: bool,
participle: bool,
subjunctive: bool,
optative: bool,
infinitive: bool,
third_declension: bool,
active: bool,
middle_passive: bool,
nominative_accusative: bool,
genitive_dative: bool,
recent_reference: Reference,
secondary_reference: Reference,

pub const empty = Preferences{
    .gpa = undefined,
    .io = undefined,
    .config = undefined,
    .accessibility = false,
    .theme = "default",
    .size = .normal,
    .use_koine = false,
    .show_strongs = false,
    .uk_order = true,
    .present = true,
    .future = false,
    .imperfect = false,
    .perfect = false,
    .pluperfect = false,
    .aorist = false,
    .mi = false,
    .indicative = true,
    .imperative = false,
    .infinitive = false,
    .participle = false,
    .subjunctive = false,
    .optative = false,
    .third_declension = false,
    .active = true,
    .middle_passive = false,
    .nominative_accusative = true,
    .genitive_dative = false,
    .recent_reference = .{
        .module = .byzantine,
        .book = .matthew,
        .chapter = 1,
        .verse = 0,
        .word = 0,
    },
    .secondary_reference = .{
        .module = .byzantine,
        .book = .matthew,
        .chapter = 1,
        .verse = 0,
        .word = 0,
    },
};

/// Load the user preferences file if one exists, and update the `display`
/// as appropriate.
pub fn load(
    self: *Preferences,
    gpa: Allocator,
    display: *Display,
    config: *const Config,
    io: std.Io,
) error{OutOfMemory}!void {
    self.* = .empty;
    self.gpa = gpa;
    self.io = io;
    self.config = config;

    const data = engine.loadPreferenceData(
        gpa,
        config,
        settings_file,
    ) catch |f| switch (f) {
        error.OutOfMemory => return error.OutOfMemory,
        else => |e| {
            warn("loadPreferences() failed. file={q} error={t}", .{
                settings_file,
                e,
            });
            return;
        },
    } orelse {
        notice("loadPreferences() no preferences file exists yet.", .{});
        return;
    };
    defer gpa.free(data);

    var iter = std.mem.tokenizeAny(u8, data, "\n\r\t= ");

    while (iter.next()) |field| {
        const value = iter.peek() orelse {
            err("Preference field {q} missing value.", .{field});
            break;
        };
        debug("preference {s}={s}", .{ field, value });
        if (std.mem.eql(u8, "use_koine", field)) {
            self.use_koine = isTrue(field, value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "show_strongs", field)) {
            self.show_strongs = isTrue(field, value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "accessibility", field)) {
            self.accessibility = isTrue(field, value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "theme", field)) {
            self.theme = display.validate_theme(value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "scale", field)) {
            self.size = Scale.parse(value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "uk_order", field)) {
            self.uk_order = isTrue(field, value);
            _ = iter.next();
        } else if (std.mem.eql(u8, "reference", field)) {
            var buffer: [500]u8 = undefined;
            const ref = revertUnderscores(&buffer, value);
            self.recent_reference = Reference.parse(ref) catch
                Reference{ .module = .byzantine, .book = .matthew, .chapter = 1, .verse = 0, .word = 0 };
            _ = iter.next();
        } else if (std.mem.eql(u8, "secondary_reference", field)) {
            var buffer: [500]u8 = undefined;
            const ref = revertUnderscores(&buffer, value);
            self.secondary_reference = Reference.parse(ref) catch
                Reference{ .module = .byzantine, .book = .matthew, .chapter = 1, .verse = 0, .word = 0 };
            _ = iter.next();
        } else {
            err("Unrecognised preference {s}={s}", .{ field, value });
        }
    }

    debug("Apply preferences", .{});
    try display.setLanguage(if (self.use_koine) Lang.greek else Lang.english);
    display.setUserScale(self.size);
    display.blind_accessibility = self.accessibility;
    _ = try display.setTheme(self.theme);
    debug("Loaded preferences. Scale={d}/{s}", .{
        display.user_scale,
        @tagName(self.size),
    });
}

pub fn revertUnderscores(buffer: []u8, value: []const u8) []const u8 {
    var ref = value;
    while (ref.len > 0 and (ref[0] == ' ' or ref[0] == '_')) ref = ref[1..];
    if (ref.len == 0) return "";
    var len: usize = 0;
    for (0..ref.len) |i| {
        buffer[i] = if (ref[i] == '_') ' ' else ref[i];
        if (buffer[i] != ' ') len = i + 1;
    }
    return buffer[0..len];
}

test revertUnderscores {
    var buffer: [100]u8 = undefined;
    try expectEqualStrings("", revertUnderscores(&buffer, ""));
    try expectEqualStrings("abc", revertUnderscores(&buffer, "abc"));
    try expectEqualStrings("abc", revertUnderscores(&buffer, "_abc_"));
    try expectEqualStrings("a b c", revertUnderscores(&buffer, "_ a_b c _"));
    try expectEqualStrings("1 john 3:1", revertUnderscores(&buffer, "1_john_3:1"));
}

pub fn applyUnderscores(buffer: []u8, value: []const u8) []const u8 {
    var ref = value;
    while (ref.len > 0 and (ref[0] == ' ' or ref[0] == '_')) ref = ref[1..];
    if (ref.len == 0) return "";
    var len: usize = 0;
    for (0..ref.len) |i| {
        buffer[i] = if (ref[i] == ' ') '_' else ref[i];
        if (buffer[i] != '_') len = i + 1;
    }
    return buffer[0..len];
}

test applyUnderscores {
    var buffer: [100]u8 = undefined;
    try expectEqualStrings("", applyUnderscores(&buffer, ""));
    try expectEqualStrings("abc", applyUnderscores(&buffer, "abc"));
    try expectEqualStrings("abc", applyUnderscores(&buffer, "_abc_"));
    try expectEqualStrings("a_b_c", applyUnderscores(&buffer, "_ a_b c _"));
    try expectEqualStrings("1_john_3:1", applyUnderscores(&buffer, "1_john_3:1"));
}

/// Save user preferences.
pub fn save(self: *const Preferences) error{OutOfMemory}!void {
    var data = std.ArrayList(u8).initCapacity(self.gpa, 5000) catch {
        warn("Save preferences out of memory.", .{});
        return error.OutOfMemory;
    };
    defer data.deinit(self.gpa);

    data.appendSliceAssumeCapacity("show_strongs=");
    if (self.show_strongs) {
        data.appendSliceAssumeCapacity("true\n");
    } else {
        data.appendSliceAssumeCapacity("false\n");
    }

    data.appendSliceAssumeCapacity("reference=");
    var out = std.Io.Writer.Allocating.init(self.gpa);
    defer out.deinit();
    self.recent_reference.format(&out.writer) catch return error.OutOfMemory;
    var buffer: [500]u8 = undefined;
    var ref = applyUnderscores(&buffer, out.written());
    data.appendSliceAssumeCapacity(ref);
    data.appendSliceAssumeCapacity("\n");

    data.appendSliceAssumeCapacity("secondary_reference=");
    out.clearRetainingCapacity();
    self.secondary_reference.format(&out.writer) catch return error.OutOfMemory;
    ref = applyUnderscores(&buffer, out.written());
    data.appendSliceAssumeCapacity(ref);
    data.appendSliceAssumeCapacity("\n");

    data.appendSliceAssumeCapacity("use_koine=");
    if (self.use_koine) {
        data.appendSliceAssumeCapacity("true\n");
    } else {
        data.appendSliceAssumeCapacity("false\n");
    }

    data.appendSliceAssumeCapacity("uk_order=");
    if (self.uk_order) {
        data.appendSliceAssumeCapacity("true\n");
    } else {
        data.appendSliceAssumeCapacity("false\n");
    }

    data.appendSliceAssumeCapacity("theme=");
    data.appendSliceAssumeCapacity(self.theme);
    data.appendSliceAssumeCapacity("\nscale=");
    data.appendSliceAssumeCapacity(@tagName(self.size));
    data.appendSliceAssumeCapacity("\naccessibility=");
    if (self.accessibility) {
        data.appendSliceAssumeCapacity("true");
    } else {
        data.appendSliceAssumeCapacity("false");
    }

    engine.savePreferenceData(
        self.gpa,
        self.io,
        self.config,
        settings_file,
        data.items,
    ) catch |e| {
        err("Failed to save preference data. {t}", .{e});
    };
}

/// Return true if a keyword/token describes a true value. Otherwise
/// returns false. Returns false and logs a warning if the value is
/// an unrecognised true or false string value.
fn isTrue(field: []const u8, value: []const u8) bool {
    if (std.ascii.eqlIgnoreCase("true", value)) return true;
    if (std.ascii.eqlIgnoreCase("false", value)) return false;
    if (std.ascii.eqlIgnoreCase("t", value)) return true;
    if (std.ascii.eqlIgnoreCase("yes", value)) return true;
    if (std.ascii.eqlIgnoreCase("y", value)) return true;
    if (std.ascii.eqlIgnoreCase("f", value)) return false;
    if (std.ascii.eqlIgnoreCase("no", value)) return false;
    if (std.ascii.eqlIgnoreCase("n", value)) return false;
    warn("Expecting true or false, found {s}={s}", .{ field, value });
    return false;
}

const std = @import("std");
const Allocator = std.mem.Allocator;
const expectEqualStrings = std.testing.expectEqualStrings;

const engine = @import("engine");
const Config = engine.Config;
const Display = engine.Display;
const Scale = engine.Scale;
const debug = engine.log.debug;
const info = engine.log.info;
const notice = engine.log.notice;
const warn = engine.log.warn;
const err = engine.log.err;

const praxis = @import("praxis");
const Lang = praxis.Lang;
const Reference = praxis.Reference;
