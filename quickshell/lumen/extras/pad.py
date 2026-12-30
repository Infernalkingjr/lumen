#!/usr/bin/python3
"""pad.py SPEED: controllers move the pointer. "rest" and "go" on stdin.
It reads /dev/input/js*, which the system gives to whoever sits at the computer, and has a pointer of its own through the compositor (wlr-virtual-pointer).
No device is made and no key of the keyboard is seen."""
import fcntl, json, os, select, socket, struct, subprocess, sys, time
SPEED = max(0.2, min(4, float(sys.argv[1]) if len(sys.argv) > 1 else 1)); WHERE = os.environ.get("LUMEN_PADS", "/dev/input")
LEFT, RIGHT, MIDDLE = 0x110, 0x111, 0x112


class Pointer:
    """As little of Wayland as it takes: find the pointer maker, make one, move it"""
    def __init__(self):
        n = os.environ.get("WAYLAND_DISPLAY", "wayland-0"); self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.s.connect(n if n.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], n)); self.s.settimeout(5)
        self.send(1, 1, struct.pack("<I", 2)); self.send(1, 0, struct.pack("<I", 3)); buf = b""; seat = maker = None        # the registry is 2, and 3 says when that's all
        while True:
            d = self.s.recv(65536)
            if not d:
                raise OSError("the compositor hung up")
            buf += d; done = False
            while len(buf) >= 8:
                who, w = struct.unpack_from("<II", buf); n = w >> 16
                if n < 8 or len(buf) < n:
                    break
                body, buf = buf[8:n], buf[n:]
                if who == 2 and w & 0xffff == 0:
                    num, k = struct.unpack_from("<II", body); face = body[8:8 + k - 1].decode()
                    if face == "wl_seat": seat = num
                    if face == "zwlr_virtual_pointer_manager_v1": maker = num
                done |= who == 3
            if done:
                break
        if maker is None:
            raise OSError("this desktop doesn't let programs have a pointer")
        self.bind(maker, "zwlr_virtual_pointer_manager_v1", 4)
        if seat is not None:
            self.bind(seat, "wl_seat", 5)
        self.send(4, 0, struct.pack("<II", 5 if seat is not None else 0, 6)); self.s.setblocking(False)

    def bind(self, num, face, new):
        b = face.encode() + b"\0"; self.send(2, 0, struct.pack("<II", num, len(b)) + b + b"\0" * (-len(b) % 4) + struct.pack("<II", 1, new))

    def send(self, who, what, body=b""):
        self.s.sendall(struct.pack("<II", who, (8 + len(body)) << 16 | what) + body)

    def do(self, what, *a):
        self.send(6, what, struct.pack("<I", int(time.monotonic() * 1000) & 0xffffffff) + b"".join(struct.pack("<i" if x < 0 else "<I", x) for x in a)); self.send(6, 4)

    def move(self, x, y): self.do(0, int(x * 256), int(y * 256))
    def button(self, b, down): self.do(2, b, 1 if down else 0)
    def scroll(self, axis, v): self.do(3, axis, int(v * 256))

    def drain(self):
        try:
            if not self.s.recv(65536):
                sys.exit(1)
        except BlockingIOError:
            pass


def curve(v):
    """Nothing near the middle, slow at first"""
    v = max(-1, min(1, v / 32767)); d = 0.16
    return 0 if abs(v) < d else (1 if v > 0 else -1) * ((abs(v) - d) / (1 - d)) ** 2


def name(fd):
    try:
        b = bytearray(80); fcntl.ioctl(fd, 0x80006A13 | 80 << 16, b)
        return b.split(b"\0")[0].decode("utf-8", "replace")[:40] or "Controller"
    except OSError:
        return "Controller"


class Lock:
    """Is the screen locked, asked of Hyprland when something is about to move. No answer counts as locked"""
    at, on = -9.0, True

    def __call__(self):
        if time.monotonic() - self.at > 0.6:
            try:
                self.on = json.loads(subprocess.run(["hyprctl", "locked", "-j"], capture_output=True, timeout=2, stdin=subprocess.DEVNULL).stdout)["locked"] is not False
            except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
                self.on = True
            self.at = time.monotonic()
        return self.on


locked = Lock()


def main():
    p = Pointer(); pads = {}; axes = {}; held = {}; rest = True; looked = 0; word = b""; last = time.monotonic(); on = select.poll(); on.register(0, select.POLLIN | select.POLLHUP); on.register(p.s, select.POLLIN)

    def up(fd):
        for b in held.pop(fd, {}).values():
            p.button(b, False)

    def gone(fd):
        up(fd); on.unregister(fd); os.close(fd); axes.pop(fd, None); print(json.dumps({"name": pads.pop(fd)[1], "here": False}), flush=True)
    while True:
        now = time.monotonic()
        if now - looked > 2:
            looked = now; have = {v[0] for v in pads.values()}
            for f in sorted(os.listdir(WHERE)) if os.path.isdir(WHERE) else []:
                f = os.path.join(WHERE, f)
                if os.path.basename(f).startswith("js") and f not in have:
                    try:
                        fd = os.open(f, os.O_RDONLY | os.O_NONBLOCK)
                    except OSError:
                        continue
                    pads[fd] = (f, name(fd)); axes[fd] = {}; held[fd] = {}; on.register(fd, select.POLLIN); print(json.dumps({"name": pads[fd][1], "here": True}), flush=True)
        busy = not rest and any(curve(v) for a in axes.values() for k, v in a.items() if k in (0, 1, 3, 4))
        for fd, what in on.poll(12 if busy else 2000):
            if fd == 0:
                d = os.read(0, 4096)
                if not d:
                    return
                word = (word + d)[-200:]
                for w in word.split(b"\n")[:-1]:
                    rest = w == b"rest"
                    if rest:
                        for f in list(held):
                            up(f); held[f] = {}
                word = word.split(b"\n")[-1]
            elif fd == p.s.fileno():
                p.drain()
            elif fd in pads:
                try:
                    d = os.read(fd, 8 * 64)
                except OSError:
                    gone(fd); continue
                if not d:
                    gone(fd); continue
                for i in range(0, len(d) - 7, 8):
                    _, v, kind, n = struct.unpack_from("<IhBB", d, i)
                    if kind & 0x7f == 2:
                        axes[fd][n] = v
                    elif kind == 1 and not rest:
                        b = {0: LEFT, 1: RIGHT, 2: MIDDLE}.get(n)
                        if b and v and n not in held[fd] and not locked():
                            held[fd][n] = b; p.button(b, True)
                        elif b and not v and n in held[fd]:
                            p.button(held[fd].pop(n), False)
        now = time.monotonic(); dt = min(0.05, now - last); last = now
        if rest or not axes:
            continue
        x, y, sx, sy = (max((curve(a.get(k, 0)) for a in axes.values()), key=abs) for k in (0, 1, 3, 4))
        if (x or y or sx or sy) and locked():
            for f in list(held):
                up(f); held[f] = {}
            continue
        if x or y:
            p.move(x * 1500 * SPEED * dt, y * 1500 * SPEED * dt)
        if sy:
            p.scroll(0, sy * 900 * SPEED * dt)
        if sx:
            p.scroll(1, sx * 900 * SPEED * dt)


try:
    main()
except (OSError, KeyError) as e:
    sys.exit(f"pad: {e}")
