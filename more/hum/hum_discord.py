"""Discord Rich Presence over Discord's local socket. Needs no extra packages."""
import json
import os
import select
import socket
import struct
import threading
import time
import uuid
from pathlib import Path

OP_HANDSHAKE, OP_FRAME, OP_CLOSE = 0, 1, 2
RETRY_SECONDS = 15
# Discord allows about five updates per 20 seconds.
MIN_SECONDS_BETWEEN_UPDATES = 4
ACTIVITY_LISTENING = 2


class Rejected(Exception):
    """Discord refused the Application ID, so retrying won't help."""


def socket_paths():
    """Where Discord puts its socket: normal, Flatpak, Vesktop or Snap installs."""
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
    folders = [
        runtime,
        runtime / "app/com.discordapp.Discord",
        runtime / "app/com.discordapp.DiscordCanary",
        runtime / ".flatpak/dev.vencord.Vesktop/xdg-run",
        runtime / "snap.discord",
    ]
    return [folder / f"discord-ipc-{n}" for folder in folders for n in range(10)]


def is_valid_id(text):
    return text.isdigit() and 17 <= len(text) <= 20


def clip(text):
    """Discord requires 2 to 128 characters."""
    text = (text or "").strip()
    if len(text) > 128:
        text = text[:127] + "…"
    return text.ljust(2)


def make_activity(title, artist, playing, start_ms=None, end_ms=None):
    activity = {
        "type": ACTIVITY_LISTENING,
        "details": clip(title),
        "state": clip(artist if playing else f"Paused · {artist}"),
    }
    if playing and start_ms:
        activity["timestamps"] = {"start": start_ms}
        if end_ms:
            activity["timestamps"]["end"] = end_ms
    return activity


def _read_frame(sock):
    def read_exactly(size):
        data = b""
        while len(data) < size:
            chunk = sock.recv(size - len(data))
            if not chunk:
                raise ConnectionError("Discord closed the connection")
            data += chunk
        return data

    op, length = struct.unpack("<II", read_exactly(8))
    return op, json.loads(read_exactly(length))


def _send_frame(sock, op, payload):
    data = json.dumps(payload).encode()
    sock.sendall(struct.pack("<II", op, len(data)) + data)


class DiscordPresence:
    """Keeps Discord showing the latest activity, on its own thread.

    The player only ever calls update(), which never blocks, so Discord being
    closed or slow can't affect playback.
    """

    def __init__(self):
        self.status = "Off"
        self._client_id = None
        self._wanted = None
        self._changed = threading.Condition()
        self._reconnect = False
        threading.Thread(target=self._run, daemon=True).start()

    def configure(self, client_id):
        """Starts with this Application ID, or turns off with None."""
        with self._changed:
            self._client_id = client_id
            self._reconnect = True
            self._changed.notify_all()

    def update(self, activity):
        """Sets what to show. None clears it."""
        with self._changed:
            self._wanted = activity
            self._changed.notify_all()

    def _connect(self, client_id):
        last_error = None
        for path in socket_paths():
            if not path.exists():
                continue
            sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            sock.settimeout(5)
            try:
                sock.connect(str(path))
                _send_frame(sock, OP_HANDSHAKE, {"v": 1, "client_id": client_id})
                op, data = _read_frame(sock)
            except (OSError, ValueError, struct.error) as error:
                sock.close()
                last_error = error
                continue
            if op == OP_CLOSE:
                sock.close()
                raise Rejected(data.get("message", "rejected"))
            if data.get("evt") == "READY":
                return sock
            sock.close()
        raise ConnectionError(str(last_error or "Discord isn't running"))

    def _run(self):
        sock, client_id, sent = None, None, None
        last_send = 0.0
        rejected_id = None
        while True:
            with self._changed:
                if self._reconnect:
                    self._reconnect = False
                    if sock:
                        sock.close()
                    sock, sent = None, None
                    rejected_id = None
                client_id = self._client_id
                wanted = self._wanted
                if client_id is None:
                    self.status = "Off"
                    self._changed.wait()
                    continue
                if client_id == rejected_id:
                    self._changed.wait()
                    continue

            try:
                if sock is None:
                    self.status = "Connecting…"
                    sock = self._connect(client_id)
                    sent = None
                    self.status = "Connected to Discord"

                readable, _, _ = select.select([sock], [], [], 0)
                if readable:
                    op, data = _read_frame(sock)
                    if op == OP_CLOSE:
                        raise ConnectionError("Discord closed the connection")
                    if data.get("evt") == "ERROR":
                        message = data.get("data", {}).get("message", "unknown")
                        self.status = f"Discord error: {message}"[:120]

                if wanted != sent:
                    wait = MIN_SECONDS_BETWEEN_UPDATES - (time.monotonic() - last_send)
                    if wait <= 0:
                        args = {"pid": os.getpid()}
                        if wanted is not None:
                            args["activity"] = wanted
                        _send_frame(
                            sock, OP_FRAME,
                            {"cmd": "SET_ACTIVITY", "args": args,
                             "nonce": uuid.uuid4().hex},
                        )
                        sent = wanted
                        last_send = time.monotonic()
                    else:
                        time.sleep(min(wait, 1))
                        continue

                with self._changed:
                    if self._wanted == sent and not self._reconnect:
                        self._changed.wait(timeout=5)

            except Rejected:
                self.status = "Discord rejected this Application ID"
                rejected_id = client_id
                sock = None
            except (OSError, ValueError, struct.error, ConnectionError):
                if sock:
                    sock.close()
                sock, sent = None, None
                self.status = "Waiting for Discord to open"
                with self._changed:
                    if not self._reconnect:
                        self._changed.wait(timeout=RETRY_SECONDS)
