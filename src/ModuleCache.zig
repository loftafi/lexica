pub const ModuleCache = @This();

/// Modules that are currently loaded and in memory.
items: std.AutoHashMap(praxis.Module, *modules.Module),

available_modules: std.ArrayList(praxis.Module),

bucket: *resources.Resources,

pub const empty: ModuleCache = .{
    .items = .empty,
    .available_modules = .empty,
    .resources = .empty,
};

/// Return a list of modules available in the app
/// resource bundle or in any supplimentary bundle.
pub fn init(
    gpa: Allocator,
    bucket: *resources.Resources,
) Allocator.Error!ModuleCache {
    var available: std.ArrayList(praxis.Module) = .empty;
    try available.append(gpa, praxis.Module.byzantine);
    try available.append(gpa, praxis.Module.nestle);
    try available.append(gpa, praxis.Module.bsb);

    return .{
        .items = .init(gpa),
        .available_modules = available,
        .bucket = bucket,
    };
}

pub fn deinit(self: *ModuleCache, gpa: Allocator) void {
    engine.log.notice("module_cache deinit {d} module(s)", .{self.items.count()});
    var iter = self.items.valueIterator();
    while (iter.next()) |item| {
        item.*.deinit(gpa);
        gpa.destroy(item.*);
    }
    self.items.deinit();
    self.available_modules.deinit(gpa);
    self.* = undefined;
}

// Return the contents of a module. Load contents from
// the app resource bundle or supplimentary bundle.
pub fn get(
    self: *ModuleCache,
    gpa: Allocator,
    io: std.Io,
    module: praxis.Module,
) Allocator.Error!?*modules.Module {
    var iter = self.items.valueIterator();
    while (iter.next()) |item| {
        if (item.*.module == module) {
            info("ModuleCache: returned module {t} from cache.", .{module});
            return item.*;
        }
    }

    debug("Module {t} not loaded. Attempt to load.", .{module});
    for (self.available_modules.items) |item| {
        if (module == item) {
            if (self.loadModule(gpa, io, module)) |m| {
                debug("Load Module {t} success.", .{module});
                const r = try gpa.create(modules.Module);
                r.* = m;
                try self.items.put(module, r);
                return r;
            } else {
                debug("Load Module {t} failed.", .{module});
            }
        }
    }

    return null;
}

fn loadModule(
    self: *ModuleCache,
    gpa: Allocator,
    io: std.Io,
    selected: praxis.Module,
) ?modules.Module {
    debug("ModuleCache: Loading '{t}'  module.", .{selected});
    const resource = self.bucket.lookupNewest(@tagName(selected), .bin) catch |e| {
        err("Error reading '{t}' from resource bundle: {t}", .{ selected, e });
        return null;
    } orelse {
        err("ModuleCache: No '{t}' bin file in resource bundle.", .{selected});
        return null;
    };

    const data = self.bucket.read(gpa, io, resource) catch |e| {
        err("Error {t} while reading module {t}.", .{ e, selected });
        return null;
    };
    defer gpa.free(data);

    debug("ModuleCache: Reading '{t}' data.len={d}", .{ selected, data.len });
    const start = std.Io.Timestamp.now(io, .real).toMilliseconds();
    var reader = std.Io.Reader.fixed(data);
    const m = modules.Module.readBinary(gpa, &reader) catch |e| {
        err("ModuleCache: Error reading '{t}' data: {t}", .{ selected, e });
        return null;
    };
    const end = std.Io.Timestamp.now(io, .real).toMilliseconds();
    info("ModuleCache: loaded '{t}' in {d}ms.", .{ selected, end - start });
    return m;
}

/// List all modules available in the app resource
/// bundle or supplimentary addons.
pub fn availableModules(self: *ModuleCache) []praxis.Module {
    return self.available_modules.items;
}

const std = @import("std");
const debug = std.log.debug;
const info = std.log.info;
const err = std.log.err;
const Allocator = std.mem.Allocator;

const modules = @import("modules");
const praxis = @import("praxis");
const resources = @import("resources");
const engine = @import("engine");
