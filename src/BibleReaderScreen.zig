/// Scroll through the biblical text
pub const BibleReaderScreen = @This();

app: *App = undefined,
panel: *Entity = undefined,
title: *Entity = undefined,
scroller: *Entity = undefined,

pub fn show(
    self: *BibleReaderScreen,
    display: *Display,
    _: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    info("choosing {s} screen: {t} ", .{self.panel.name, self.panel.visible});
    if (display.currentPanel()) |current| if (current == self.panel) return;
    try display.choosePanel(self.panel.name, event);
    if (display.root.getChildByName("menu")) |child| {
        child.visible = .hidden;
    }
}

pub fn setup(self: *BibleReaderScreen, book: praxis.Book) Allocator.Error!void {
    _ = self;
    _ = book;
}

pub fn init(self: *BibleReaderScreen, app: *App) !void {
    self.app = app;

    try app.display.requireResourceRecord("dict", .bin);

    _ = try app.display.appendPanel(
        \\panel:panel name "bible.screen" choosable
        \\  hidden vertical
        \\  layout grows grows align centre centre
        \\{
        \\  label:title text "label"
        \\    layout grows shrinks align centre centre
        \\    pad left=2em right=2em
        \\  panel name "spacer" rect 30 30 layout fixed fixed
        \\  panel:scroller layout grows shrinks  scroll vertical
        \\    vertical align start start
        \\    pad left=1em right=1em minimum height=7em spacing 0.5em
        \\}
    , BibleReaderScreen, self);

    _ = try self.panel.append(
        \\button name "back" can_focus
        \\    rect x=0 y=0 width=55 height=55
        \\    layout fixed fixed float
        \\    pad left=10 right=10 top=10 bottom=10
        \\    icon_size width=35 height=35
        \\    icon_default "icon-back"
        \\    icon_pressed "icon-back"
        \\    icon_hover "icon-back"
        \\    on_pressed tapBack
        , BibleReaderScreen, self, app.display);

}

pub fn deinit(self: *BibleReaderScreen) void {
    _ = self;
}

pub fn tapBack(
    self: *BibleReaderScreen,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    try self.app.search_screen.show(display, entity, event);
}

const std = @import("std");
const Allocator = std.mem.Allocator;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const info = engine.log.info;

const praxis = @import("praxis");
const Lang = praxis.Lang;
const Form = praxis.Form;

const App = @import("App.zig");
