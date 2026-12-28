"""MPRIS: lets media keys and GNOME's top-bar player control Hum."""
import zlib

from gi.repository import Gio, GLib

BUS_NAME = "org.mpris.MediaPlayer2.hum"
PATH = "/org/mpris/MediaPlayer2"
ROOT = "org.mpris.MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
PROPERTIES = "org.freedesktop.DBus.Properties"
NO_TRACK = "/org/mpris/MediaPlayer2/TrackList/NoTrack"
LOOPS = {"off": "None", "all": "Playlist", "one": "Track"}

XML = """<node>
 <interface name="org.mpris.MediaPlayer2">
  <method name="Raise"/><method name="Quit"/>
  <property name="CanQuit" type="b" access="read"/>
  <property name="CanRaise" type="b" access="read"/>
  <property name="HasTrackList" type="b" access="read"/>
  <property name="Identity" type="s" access="read"/>
  <property name="DesktopEntry" type="s" access="read"/>
  <property name="SupportedUriSchemes" type="as" access="read"/>
  <property name="SupportedMimeTypes" type="as" access="read"/>
 </interface>
 <interface name="org.mpris.MediaPlayer2.Player">
  <method name="Next"/><method name="Previous"/><method name="Pause"/>
  <method name="PlayPause"/><method name="Stop"/><method name="Play"/>
  <method name="Seek"><arg direction="in" name="Offset" type="x"/></method>
  <method name="SetPosition">
   <arg direction="in" name="TrackId" type="o"/>
   <arg direction="in" name="Position" type="x"/>
  </method>
  <method name="OpenUri"><arg direction="in" name="Uri" type="s"/></method>
  <signal name="Seeked"><arg name="Position" type="x"/></signal>
  <property name="PlaybackStatus" type="s" access="read"/>
  <property name="LoopStatus" type="s" access="readwrite"/>
  <property name="Rate" type="d" access="readwrite"/>
  <property name="Shuffle" type="b" access="readwrite"/>
  <property name="Metadata" type="a{sv}" access="read"/>
  <property name="Volume" type="d" access="readwrite"/>
  <property name="Position" type="x" access="read"/>
  <property name="MinimumRate" type="d" access="read"/>
  <property name="MaximumRate" type="d" access="read"/>
  <property name="CanGoNext" type="b" access="read"/>
  <property name="CanGoPrevious" type="b" access="read"/>
  <property name="CanPlay" type="b" access="read"/>
  <property name="CanPause" type="b" access="read"/>
  <property name="CanSeek" type="b" access="read"/>
  <property name="CanControl" type="b" access="read"/>
 </interface>
</node>"""


def track_path(track):
    return f"/local/hum/track/t{zlib.crc32(track['id'].encode()):08x}"


class MediaControls:
    """Publishes the window's player on the session bus. UI thread only.

    Properties are answered in on_call (GDBus sends Get/GetAll/Set there when no
    property handlers are given), which avoids PyGObject's closure quirks.
    """

    def __init__(self, window, cover_path):
        self.window = window
        self.cover_path = cover_path  # track -> Path or None
        self.connection = None
        self.sent = {}
        self.node = Gio.DBusNodeInfo.new_for_xml(XML)
        self.owner = Gio.bus_own_name(
            Gio.BusType.SESSION, BUS_NAME, Gio.BusNameOwnerFlags.NONE,
            self.on_bus, None, None,
        )

    def on_bus(self, connection, _name):
        for interface in self.node.interfaces:
            connection.register_object(PATH, interface, self.on_call, None, None)
        self.connection = connection

    # ---------------------------------------------------------- values

    def root_values(self):
        return {
            "CanQuit": GLib.Variant("b", True),
            "CanRaise": GLib.Variant("b", True),
            "HasTrackList": GLib.Variant("b", False),
            "Identity": GLib.Variant("s", "Hum"),
            "DesktopEntry": GLib.Variant("s", "local.hum.Player"),
            "SupportedUriSchemes": GLib.Variant("as", []),
            "SupportedMimeTypes": GLib.Variant("as", []),
        }

    def player_values(self):
        window = self.window
        track = window.current
        if window.player.is_playing() or (window.loading and not window.hold):
            status = "Playing"
        elif track and window.player.position() > 0:
            status = "Paused"
        else:
            status = "Stopped"
        metadata = {"mpris:trackid": GLib.Variant("o", NO_TRACK)}
        if track:
            metadata = {
                "mpris:trackid": GLib.Variant("o", track_path(track)),
                "xesam:title": GLib.Variant("s", track["title"]),
                "xesam:artist": GLib.Variant("as", [track["artist"]]),
                "xesam:album": GLib.Variant("s", track.get("album") or ""),
            }
            length = window.player.duration() or (track.get("duration_ms") or 0) / 1000
            if length:
                metadata["mpris:length"] = GLib.Variant("x", int(length * 1e6))
            cover = self.cover_path(track)
            if cover:
                metadata["mpris:artUrl"] = GLib.Variant("s", cover.as_uri())
        has_queue = bool(window.queue)
        return {
            "PlaybackStatus": GLib.Variant("s", status),
            "LoopStatus": GLib.Variant("s", LOOPS[window.loop_mode]),
            "Rate": GLib.Variant("d", float(window.player.effects.get("speed", 1.0))),
            "Shuffle": GLib.Variant("b", window.shuffle),
            "Metadata": GLib.Variant("a{sv}", metadata),
            "Volume": GLib.Variant("d", window.volume.get_value()),
            "Position": GLib.Variant("x", int(window.position() * 1e6)),
            "MinimumRate": GLib.Variant("d", min(0.25, float(window.player.effects.get("speed", 1.0)))),
            "MaximumRate": GLib.Variant("d", max(4.0, float(window.player.effects.get("speed", 1.0)))),
            "CanGoNext": GLib.Variant("b", has_queue),
            "CanGoPrevious": GLib.Variant("b", has_queue),
            "CanPlay": GLib.Variant("b", track is not None),
            "CanPause": GLib.Variant("b", track is not None),
            "CanSeek": GLib.Variant("b", track is not None),
            "CanControl": GLib.Variant("b", True),
        }

    def values(self, interface):
        return self.root_values() if interface == ROOT else self.player_values()

    def update(self):
        """Tells listeners what changed. Called on every tick; Position never is."""
        if self.connection is None:
            return
        values = self.player_values()
        del values["Position"]
        changed = {}
        for key, value in values.items():
            text = value.print_(False)
            if self.sent.get(key) != text:
                self.sent[key] = text
                changed[key] = value
        if changed:
            self.connection.emit_signal(
                None, PATH, PROPERTIES, "PropertiesChanged",
                GLib.Variant("(sa{sv}as)", (PLAYER, changed, [])),
            )

    # ---------------------------------------------------------- calls

    def on_call(self, _connection, _sender, _path, interface, method, params, invocation):
        try:
            result = self.handle(interface, method, params.unpack())
        except Exception as error:  # a bad request must not take Hum down
            invocation.return_dbus_error(
                "org.mpris.MediaPlayer2.Hum.Error", str(error)[:200]
            )
            return
        invocation.return_value(result)

    def handle(self, interface, method, args):
        window = self.window
        if interface == PROPERTIES:
            if method == "Get":
                return GLib.Variant("(v)", (self.values(args[0])[args[1]],))
            if method == "GetAll":
                return GLib.Variant("(a{sv})", (self.values(args[0]),))
            if method == "Set":
                self.set_property(args[1], args[2])
                return None
        actions = {
            "Raise": window.present,
            "Quit": window.close,
            "Next": window.next,
            "Previous": window.previous,
            "Stop": window.stop_playback,
            "PlayPause": window.toggle_play,
            "Play": window.play,
            "Pause": window.pause,
            "OpenUri": lambda: None,
        }
        if method in actions:
            actions[method]()
            return None
        if method == "Seek" and window.current:
            target = max(window.position() + args[0] / 1e6, 0)
            window.seek(target)
            self.seeked(target)
            return None
        if method == "SetPosition" and window.current:
            if args[0] == track_path(window.current):
                window.seek(args[1] / 1e6)
                self.seeked(args[1] / 1e6)
            return None
        return None

    def set_property(self, name, value):
        window = self.window
        if name == "LoopStatus":
            mode = {v: k for k, v in LOOPS.items()}.get(value)
            if mode:
                window.set_loop_mode(mode)
                window.library.set_setting("loop", mode)
        elif name == "Shuffle":
            window.set_shuffle(bool(value))
        elif name == "Volume":
            window.volume.set_value(min(max(float(value), 0), 1))

    def seeked(self, seconds):
        if self.connection:
            self.connection.emit_signal(
                None, PATH, PLAYER, "Seeked", GLib.Variant("(x)", (int(seconds * 1e6),))
            )
