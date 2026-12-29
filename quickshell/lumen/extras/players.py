#!/usr/bin/env python3
"""players.py ADDRESS: how many play on a Minecraft server, as {"online": 3, "max": 20}. For the bar's piece.
It asks the way the game's own server list does (nobody joins), and first looks for where a name points (its SRV record)."""
import json, os, random, socket, struct, sys, time

LIMIT = 6
until = time.monotonic() + LIMIT


def left():
    t = until - time.monotonic()
    if t <= 0: raise TimeoutError
    return t


def srv(name):
    """Where _minecraft._tcp.NAME points, or None. Straight to the computer's DNS server: Python has nothing for SRV."""
    try:
        dns = next(l.split()[1] for l in open("/etc/resolv.conf") if l.startswith("nameserver"))
        me = random.randrange(65536)
        ask = struct.pack(">6H", me, 0x100, 1, 0, 0, 0) + b"".join(bytes([len(p)]) + p for p in b"_minecraft._tcp".split(b".") + name.encode("idna").split(b".")) + b"\0" + struct.pack(">2H", 33, 1)
        with socket.socket(socket.AF_INET6 if ":" in dns else socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.settimeout(2); s.connect((dns, 53)); s.send(ask); d = s.recv(4096)
        if struct.unpack_from(">H", d)[0] != me: return None
        def text(at):       # a name in the answer, and where it ends. Parts can point back
            out, end, hops = [], None, 0
            while d[at]:
                if d[at] >= 192:
                    end = end or at + 2; at = (d[at] & 63) << 8 | d[at + 1]; hops += 1
                    if hops > 20: raise ValueError
                else: out.append(d[at + 1:at + 1 + d[at]].decode("ascii")); at += d[at] + 1
            return ".".join(out), end or at + 1
        at = text(12)[1] + 4
        for _ in range(struct.unpack_from(">H", d, 6)[0]):
            at = text(at)[1]; kind, _, _, size = struct.unpack_from(">2HIH", d, at); at += 10
            if kind == 33: return text(at + 6)[0], struct.unpack_from(">H", d, at + 4)[0]
            at += size
    except (OSError, ValueError, IndexError, StopIteration, UnicodeError, struct.error): pass
    return None


def var(n):
    out = b""
    while n > 127: out += bytes([n & 127 | 128]); n >>= 7
    return out + bytes([n])


def main(address):
    host, _, port = address.partition(":")
    to = (host, int(port)) if port else srv(host) or (host, 25565)
    with socket.create_connection(to, timeout=min(4, left())) as s:
        def take(n):
            out = b""
            while len(out) < n:
                s.settimeout(left()); part = s.recv(min(65536, n - len(out)))
                if not part: raise ValueError("it hung up")
                out += part
            return out
        def number():
            n = 0
            for i in range(5):
                b = take(1)[0]; n |= (b & 127) << 7 * i
                if b < 128: return n
            raise ValueError("not a number")
        def send(b): s.sendall(var(len(b)) + b)
        name = host.encode("idna")
        send(b"\0" + var(767) + var(len(name)) + name + struct.pack(">H", to[1]) + b"\1"); send(b"\0")
        number()
        if number() != 0: raise ValueError("not the answer")
        size = number()
        if size > 1 << 20: raise ValueError("too much")
        p = json.loads(take(size))["players"]
    print(json.dumps({"online": max(0, int(p["online"])), "max": max(0, int(p["max"]))}))


try: main(sys.argv[1])
except Exception as e: sys.exit("players: " + str(e)[:200])
