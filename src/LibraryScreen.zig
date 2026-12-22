/// Choose a library module to view.
pub const LibraryScreen = @This();

app: *App = undefined,
panel: *Entity = undefined,
scroller: *Entity = undefined,
info2: *Entity = undefined,
new_list_button: *Entity = undefined,
bottom_spacer: *Entity = undefined,

pub fn init(
    self: *LibraryScreen,
    context: *App,
) (engine.Error || error{ OutOfMemory, UnknownImageFormat, ResourceNotFound, ResourceReadError } || Resources.Error)!void {
    var display = context.display;
    self.app = context;

    _ = try display.appendPanel(
        \\panel:panel name "library.menu" spacing 5 vertical hidden
        \\  choosable avoid_safe_area
        \\  layout grows grows
        \\  align centre start
        \\  minimum 100 100
        \\  maximum width=420
        \\  pad left=1em right=1em bottom=50 top=0.5em
        \\{
        \\  panel horizontal
        \\    layout grows shrinks align centre centre
        \\    spacing 0.4em pad bottom=1em
        \\  {
        \\    button name "heading_icon" icon_default "icon-library" never_focus
        \\      rect width=1.5em height=1.5em
        \\      layout fixed fixed
        \\      align centre centre style tinted
        \\      icon_size width=1.5em height=1.5em
        \\
        \\    label name "heading_text" text "LIBRARY"
        \\      style tinted accessibility_focus
        \\      layout shrinks shrinks align centre centre
        \\      text_size heading
        \\      pad top=0em bottom=0em
        \\  }
        \\  panel:scroller name "scroll.panel" vertical spacing 0.5em
        \\    layout grows grows align centre start
        \\    minimum height=600 scroll vertical weight 10
        \\  {
        \\  }
        \\  panel:bottom_spacer name "bottom.spacer" horizontal
        \\    layout fixed fixed rect 2em 2em
        \\}
    , LibraryScreen, self);

    _ = try self.initBookPanel(display, self.scroller, "Byzantine GNT", "Byzantine", .byzantine);
    _ = try self.initBookPanel(display, self.scroller, "Nestle 1904 GNT", "Nestle", .nestle);
    _ = try self.initBookPanel(display, self.scroller, "Berean Standard Bible", "BSB", .bsb);
}

pub fn initBookPanel(
    self: *LibraryScreen,
    display: *Display,
    parent: *Entity,
    name: []const u8,
    display_code: []const u8,
    module: praxis.Module,
) engine.Error!*Entity {
    const panel = try parent.append(
        \\panel name "book.module" horizontal visible
        \\  aria_label "Resource Button Row" can_focus
        \\  pad left=0.5em right=0.5em top=0.5em bottom=0.5em
        \\  layout grows shrinks style faded
        \\  on_pressed tapModule
        \\  image_corner_radius=14 corner_radius=0.75em
        \\  background_image "white rounded rect"
        \\{
        \\  sprite layout fixed fixed rect width=1em height=1em
        \\    background_image "icon book" fit never_focus
        \\    style tinted
        \\  panel layout grows shrinks weight 10 horizontal minimum height=1em {
        \\    label name "resource_heading" style normal never_focus
        \\      minimum width=30 height=10
        \\      text_size normal pad left=0.25em
        \\      text "Byzantine GNT" style faded
        \\  }
        \\  label name "resource_code" accessibility_focus style faded
        \\    minimum width=30 layout shrinks shrinks
        \\    text "-" text_size small
        \\}
    , LibraryScreen, self, display);
    if (panel.getChild(1)) |p| {
        if (p.getChildByName("resource_heading")) |name_label| {
            try name_label.setText(display, name);
        }
    }
    if (panel.getChildByName("resource_code")) |code_label| {
        try code_label.setText(display, display_code);
    }
    panel.name = @tagName(module);
    return panel;
}

pub fn show(
    self: *LibraryScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    try self.app.menu_ui.displayMenus(display, entity);
    if (display.currentPanel()) |current| if (current == self.panel) return;
    self.setup() catch |e| {
        if (e == error.OutOfMemory) return error.OutOfMemory;
        err("update_lists failed: {any}", .{e});
    };
    try display.choosePanel(self.panel.name, event);
}

pub fn deinit(self: *LibraryScreen) void {
    self.* = undefined;
}

pub fn setup(self: *LibraryScreen) (error{ OutOfMemory, UnknownImageFormat, ResourceNotFound, ResourceReadError } || engine.Error || Resources.Error)!void {
    const display = self.app.display;
    display.relayout();
}

pub fn tapModule(
    self: *LibraryScreen,
    display: *Display,
    entity: *Entity,
    event: *Event,
) error{OutOfMemory}!void {
    info("Tapped module {s}", .{entity.name});

    const module = praxis.Module.parse(entity.name).value;
    if (module == .unknown) {
        err("Module {q} not recognised.", .{entity.name});
        return;
    }

    if (try self.app.module_cache.get(self.app.allocator, self.app.io, module)) |m| {
        info("Tapped module {t} - Setting as default", .{module});
        self.app.default_bible = m;
        self.app.preference.recent_reference.module = m.module;
        try self.app.bible_reader_screen.setup(
            self.app.default_bible,
            &self.app.preference.recent_reference,
            .library,
        );
        try self.app.bible_reader_screen.show(display, entity, event);
    } else {
        err("Tapped module {s} - Module not found", .{entity.name});
    }
}

pub fn tapAddModule(
    self: *LibraryScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    _ = self;
    _ = display;
    _ = entity;
    _ = event;
    //try self.app.list_new.show(display, entity, event);
}

const std = @import("std");
const Allocator = std.mem.Allocator;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const err = engine.log.err;
const warn = engine.log.warn;
const info = engine.log.info;
const notice = engine.log.notice;
const debug = engine.log.debug;

const praxis = @import("praxis");
const Lexeme = praxis.Lexeme;
const Reference = praxis.Reference;

const App = @import("App.zig");
const MenuUI = @import("MenuUI.zig");
const Resources = @import("resources").Resources;
const Lists = @import("Lists.zig");
