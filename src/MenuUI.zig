/// Display menu overlays.
pub const MenuUI = @This();

app: *App = undefined,
panel: *Entity = undefined,

progress_bar: *Entity = undefined,
toolbar: *Entity = undefined,

search_button: *Entity = undefined,
library_button: *Entity = undefined,
parsing_button: *Entity = undefined,
preferences_button: *Entity = undefined,

pub fn init(self: *MenuUI, app: *App) !void {
    self.app = app;
    var display = app.display;

    self.panel = try display.appendPanel(
        \\panel:panel name "menu" hidden not_choosable avoid_safe_area vertical
        \\  layout grows grows align start start
        \\  on_visibility displayMenus
        \\  on_resized positionMenus
        \\{
        \\  panel:progress_bar hidden
        \\    pad top=1.0em bottom=0em left=2.5em right=2.5em
        \\    layout grows shrinks align centre centre
        \\      minimum height=1em
        \\  {
        \\
        \\    progress_bar never_focus name "progress_bar"
        \\      layout grows grows
        \\      minimum width=100 height=12
        \\      maximum width=800 height=12
        \\      image "white rounded rect"
        \\      corner_radius 6 image_corner_radius 14
        \\  }
        \\
        \\  panel:toolbar visible name "toolbar" horizontal
        \\    pad top=0em bottom=0.1em left=0em right=0em
        \\    layout shrinks shrinks float spacing 2
        \\  {
        \\    button:library_button name "library.tool"
        \\      layout shrinks shrinks
        \\      pad 0.5em 0.5em 0.5em 0.5em
        \\      icon_size width=1.5em height=1.5em
        \\      on_pressed showLibraryScreen
        \\      icon_default "icon-library"
        \\      icon_hover "icon-library"
        \\      icon_pressed "icon-library"
        \\
        \\    button:search_button name "search.tool"
        \\      layout shrinks shrinks
        \\      pad 0.5em 0.5em 0.5em 0.5em
        \\      icon_size width=1.5em height=1.5em
        \\      on_pressed showSearchScreen
        \\      icon_default "icon-list-search"
        \\      icon_hover "icon-list-search"
        \\      icon_pressed "icon-list-search"
        \\
        \\    button:parsing_button name "parsing.tool"
        \\      layout shrinks shrinks
        \\      pad 0.5em 0.5em 0.5em 0.5em
        \\      icon_size width=1.5em height=1.5em
        \\      on_pressed showParsingScreen
        \\      icon_default "icon-parsing-check"
        \\      icon_hover "icon-parsing-check"
        \\      icon_pressed "icon-parsing-check"
        \\
        \\    button:preferences_button name "preferences.tool"
        \\      layout shrinks shrinks
        \\      pad 0.5em 0.5em 0.5em 0.5em
        \\      icon_size width=1.5em height=1.5em
        \\      on_pressed showPreferencesScreen
        \\      icon_default "icon settings"
        \\      icon_hover "icon settings"
        \\      icon_pressed "icon settings"
        \\  }
        \\}
    , MenuUI, self);
}

pub fn deinit(self: *MenuUI) void {
    self.* = undefined;
}

pub fn showLibraryScreen(
    self: *MenuUI,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    notice("Picked Library Screen", .{});
    try self.app.library.show(display, entity, event);
}

pub fn showSearchScreen(
    self: *MenuUI,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    notice("Picked Search Screen", .{});
    try self.app.search_screen.show(display, entity, event);
}

pub fn showParsingScreen(
    self: *MenuUI,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    notice("Picked Parsing Screen", .{});
    try self.app.parsing_menu.show(display, entity, event);
}

pub fn showPreferencesScreen(
    self: *MenuUI,
    display: *Display,
    entity: *Entity,
    event: *const Event,
) error{OutOfMemory}!void {
    notice("Picked Preferences Screen", .{});
    try self.app.preferences.show(display, entity, event);
}

/// Custom code to handle positioning of the progress bar while the
/// user is participating in a quiz.
pub fn positionMenus(self: *MenuUI, display: *Display, entity: *Entity) bool {
    //info("positioning menus",.{});
    self.positionToolbar(display, entity);
    self.positionProgressBar(display, entity);
    return false;
}

pub fn displayMenus(self: *MenuUI, display: *Display, entity: *Entity) Allocator.Error!void {
    //info("menus going visible",.{});
    display.need_relayout = true;
    try self.app.menu_ui.panel.setVisibility(display, .visible);
    _ = self.positionMenus(display, entity);
}

pub fn positionProgressBar(self: *MenuUI, display: *Display, _: *Entity) void {
    if (self.progress_bar.visible != .visible) return;
    const progress_centre = display.root.rect.width / 2 - self.progress_bar.rect.width / 2;
    self.progress_bar.rect.x = progress_centre;
    self.progress_bar.rect.y = display.safe_area.top;
}

pub fn positionToolbar(self: *MenuUI, display: *Display, _: *Entity) void {
    const toolbar_x = (display.root.rect.width / 2) -
        (self.toolbar.rect.width / 2) +
        display.safe_area.left;
    const toolbar_y = display.root.rect.height -
        display.root.pad.bottom -
        self.toolbar.rect.height;

    self.toolbar.rect.x = toolbar_x;
    self.toolbar.rect.y = toolbar_y;
}

const std = @import("std");
const Allocator = std.mem.Allocator;

const engine = @import("engine");
const Display = engine.Display;
const Entity = engine.Entity;
const Event = engine.Event;
const info = engine.log.info;
const err = engine.log.err;
const notice = engine.log.notice;

const ac = @import("App.zig");
const App = ac.App;

const ParsingMenuScreen = @import("ParsingMenuScreen.zig");
const PreferencesScreen = @import("PreferencesScreen.zig");
const SearchScreen = @import("SearchScreen.zig");
