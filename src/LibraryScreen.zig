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
}

pub fn show(
    self: *LibraryScreen,
    display: *Display,
    _: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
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
    _ = self;
    _ = display;
    _ = entity;
    _ = event;
    //if (self.app.lists.lookup(element.type.label.text)) |list| {
    //    try self.app.parsing_setup.study_by_list(display, list, App.Screen.parsing_menu, event);
    //    info("Picked list to study {s}", .{list.name.items});
    //    return;
    //}
    ////err("Unknown list picked {s}", .{element.name});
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

const App = @import("App.zig");
const MenuUI = @import("MenuUI.zig");
const Resources = @import("resources").Resources;
const Lists = @import("Lists.zig");
