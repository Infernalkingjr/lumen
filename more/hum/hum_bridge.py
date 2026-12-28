"""Local bridge so other apps can follow hum.

Serves http://127.0.0.1:47811/now on this computer only. Read-only.
"""
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST, PORT = "127.0.0.1", 47811
# Only for trying a second hum next to the real one. Other apps expect 47811.
if os.environ.get("HUM_BRIDGE_PORT", "").isdigit():
    PORT = int(os.environ["HUM_BRIDGE_PORT"])


class Bridge:
    def __init__(self):
        self._lock = threading.Lock()
        self._state = {"active": False}
        self._lines_key = None
        self._lines = []
        self.server = None
        try:
            self.server = ThreadingHTTPServer((HOST, PORT), self._handler())
            self.server.daemon_threads = True
            threading.Thread(target=self.server.serve_forever, daemon=True).start()
        except OSError:
            self.server = None  # port taken (another hum running): just skip

    def _handler(self):
        bridge = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *_):
                pass

            def do_GET(self):
                path = self.path.split("?")[0]
                if path not in ("/now", "/"):
                    self.send_error(404)
                    return
                body = json.dumps(bridge.snapshot()).encode()
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                self.wfile.write(body)

        return Handler

    @staticmethod
    def _flatten(lyrics):
        out = []
        for line in (lyrics or {}).get("lines") or []:
            text = "".join(w.get("text", "") for w in line.get("words") or []).strip()
            words = [{"start": w.get("start"), "text": w.get("text", "")}
                     for w in line.get("words") or []]
            out.append({"start": line.get("start"), "end": line.get("end"),
                        "text": text, "words": words})
        return out

    def update(self, track, playing, position, duration, lyrics, rate=1.0):
        """Called from hum's GTK tick with the current state."""
        key = (track or {}).get("id"), id(lyrics)
        with self._lock:
            if key != self._lines_key:
                self._lines_key = key
                self._lines = self._flatten(lyrics)
            if not track:
                self._state = {"active": False}
                return
            self._state = {
                "active": True,
                "id": track.get("id"),
                "title": track.get("title", ""),
                "artist": track.get("artist", ""),
                "playing": bool(playing),
                "position": float(position or 0),
                "duration": float(duration or 0),
                "at": time.time(),
                "rate": float(rate or 1.0),
                "synced": bool((lyrics or {}).get("synced")),
                "lines": self._lines,
            }

    def snapshot(self):
        with self._lock:
            state = dict(self._state)
        if state.get("active"):
            state["now"] = time.time()
        return state

    def close(self):
        if self.server:
            # shutdown() waits up to half a second, which would hold up closing.
            threading.Thread(target=self.server.shutdown, daemon=True).start()
