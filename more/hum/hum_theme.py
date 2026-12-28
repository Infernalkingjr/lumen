"""Makes Hum follow the Omarchy desktop theme, with a frosted-glass window.

The colours come from the same file the terminals use
(~/.local/state/omarchy/current/theme/colors.toml). Hum re-reads it whenever
the theme changes, so switching theme repaints the open window.

The window and side panels are semi-transparent; Hyprland's blur then frosts
whatever is behind them. Popups and dialogs stay solid so text stays readable.
Set HUM_GLASS (0 = clear, 1 = solid) to change how see-through it is.
"""
import os
import tomllib
from pathlib import Path

from gi.repository import Adw, Gdk, GLib, Gtk

STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
THEME_DIR = Path(os.environ.get("HUM_THEME_DIR", STATE / "omarchy" / "current"))
COLORS = THEME_DIR / "theme" / "colors.toml"
GENERATION = THEME_DIR / "theme.generation"


def _glass():
    try:
        return min(1.0, max(0.0, float(os.environ.get("HUM_GLASS", "0.72"))))
    except ValueError:
        return 0.72


def _rgb(value, fallback):
    try:
        value = str(value).lstrip("#")
        return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))
    except (ValueError, IndexError):
        return fallback


def _mix(a, b, amount):
    return tuple(round(x + (y - x) * amount) for x, y in zip(a, b))


def _css(rgb, alpha=1.0):
    return f"rgba({rgb[0]}, {rgb[1]}, {rgb[2]}, {alpha:.3f})"


def _luma(rgb):
    return (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255


def read_palette():
    """Returns the theme's colours, or None if there is no readable theme."""
    try:
        with open(COLORS, "rb") as handle:
            data = tomllib.load(handle)
    except (OSError, tomllib.TOMLDecodeError):
        return None
    bg = _rgb(data.get("background"), (30, 30, 30))
    fg = _rgb(data.get("foreground"), (230, 230, 230))
    return {
        "dark": data.get("mode", "dark") != "light",
        "bg": bg,
        "fg": fg,
        "accent": _rgb(data.get("accent"), (120, 160, 255)),
    }


def build_colours(palette, glass):
    """CSS @define-color lines that override the desktop's named colours."""
    bg, fg, accent = palette["bg"], palette["fg"], palette["accent"]
    black, white = (0, 0, 0), (255, 255, 255)
    solid = _mix(bg, fg, 0.07)  # popups and dialogs: opaque, a touch lighter
    side = _mix(bg, black, 0.22 if palette["dark"] else 0.06)
    accent_fg = black if _luma(accent) > 0.55 else white
    lines = {
        "window_bg_color": _css(bg, glass),
        "window_fg_color": _css(fg),
        "view_bg_color": "transparent",
        "view_fg_color": _css(fg),
        "headerbar_bg_color": "transparent",
        "headerbar_fg_color": _css(fg),
        "card_bg_color": _css(fg, 0.06),
        "card_fg_color": _css(fg),
        "popover_bg_color": _css(solid),
        "popover_fg_color": _css(fg),
        "dialog_bg_color": _css(solid),
        "dialog_fg_color": _css(fg),
        "sidebar_bg_color": _css(side, min(1.0, glass + 0.08)),
        "sidebar_fg_color": _css(fg),
        "accent_color": _css(accent),
        "accent_bg_color": _css(accent),
        "accent_fg_color": _css(accent_fg),
        "hum_sidebar_bg": _css(side, min(1.0, glass + 0.08)),
        "hum_player_bg": _css(side, min(1.0, glass + 0.14)),
    }
    return "\n".join(f"@define-color {name} {value};" for name, value in lines.items())


class ThemeStyle:
    """Loads Hum's stylesheet on top of the current theme and keeps it fresh."""

    def __init__(self, css_path):
        self.css_path = Path(css_path)
        self.provider = Gtk.CssProvider()
        self.signature = None
        # Above USER, or a custom theme in ~/.config/gtk-4.0 repaints Hum grey.
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), self.provider,
            Gtk.STYLE_PROVIDER_PRIORITY_USER + 1,
        )
        self.reload()
        GLib.timeout_add_seconds(2, self.check)

    @staticmethod
    def _stamp():
        stamp = []
        for path in (COLORS, GENERATION):
            try:
                stamp.append(path.stat().st_mtime_ns)
            except OSError:
                stamp.append(None)
        return tuple(stamp)

    def check(self):
        if self._stamp() != self.signature:
            self.reload()
        return True  # keep polling

    def reload(self):
        self.signature = self._stamp()
        layout = self.css_path.read_text()
        palette = read_palette()
        manager = Adw.StyleManager.get_default()
        if palette is None:
            manager.set_color_scheme(Adw.ColorScheme.DEFAULT)
            self.provider.load_from_string(layout)
            return
        manager.set_color_scheme(
            Adw.ColorScheme.FORCE_DARK if palette["dark"] else Adw.ColorScheme.FORCE_LIGHT
        )
        # The colours go last so they win over the defaults in the layout sheet.
        self.provider.load_from_string(layout + "\n" + build_colours(palette, _glass()))
