#!/usr/bin/python3
"""cover.py ADDRESS FOLDER: a song's picture, small and square, in FOLDER, and the colours in it: {"file": …, "colours": [[how many, "#rrggbb"], …]}
The address comes from whatever plays music, a web page too, so it isn't trusted: only addresses out on the internet are asked,
one request for each, and only a real JPEG, PNG or WebP is opened, as what it is."""
import hashlib, ipaddress, json, os, re, secrets, socket, stat, subprocess, sys, urllib.parse
MOST = 12_000_000


def outside(ip):
    """Not this computer, and not something at home"""
    ip = ipaddress.ip_address(ip.split("%")[0])
    if ip.version == 6:
        if ip.ipv4_mapped: ip = ip.ipv4_mapped
        elif ip in ipaddress.ip_network("64:ff9b::/96"): ip = ipaddress.ip_address(int(ip) & 0xffffffff)
        elif ip.sixtofour: ip = ip.sixtofour
        elif ip.teredo: return False
    return ip.is_global and not (ip.is_multicast or ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved or ip.is_unspecified)


def ask(url):
    """One request: (the picture, "") or (nothing, where it says to go)"""
    u = urllib.parse.urlsplit(url)
    if u.scheme not in ("http", "https") or u.username is not None or u.password is not None or not u.hostname: raise ValueError("not an address")
    port = u.port or (443 if u.scheme == "https" else 80); host = u.hostname
    if ":" not in host:
        host = host.encode("idna").decode()
        if not re.fullmatch(r"[A-Za-z0-9._-]+", host): raise ValueError("not an address")
    ips = list(dict.fromkeys(a[4][0] for a in socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)))
    if not ips or not all(outside(i) for i in ips): raise ValueError("not on the internet")
    show = lambda i: f"[{i}]" if ":" in i else i
    if ":" in host or re.fullmatch(r"[0-9a-fA-Fx.]+", host) and re.search(r"(^|\.)(0x[0-9a-fA-F]*|\d+)\.?$", host): host = show(ips[0])      # a number: written the plain way
    # put together again from what was checked, so curl can't read it in another way. And it goes to the machine that was checked
    ask_ = f"{u.scheme}://{host}:{port}{urllib.parse.quote(u.path or '/', safe='/%:@!$&()*+,;=~-._')}" + ("?" + urllib.parse.quote(u.query, safe="/%:@!$&()*+,;=~-._?") if u.query else "")
    p = subprocess.Popen(["curl", "-q", "--globoff", "-fsS", "--noproxy", "*", "--proto", "=http,https", "--max-redirs", "0", "-m", "12", "--max-filesize", str(MOST), "--resolve", f"{host}:{port}:{','.join(map(show, ips))}", "-w", "%{stderr}\n%{http_code} %{redirect_url}", "--", ask_],
                         stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        data = p.stdout.read(MOST + 1)
        if len(data) > MOST: raise ValueError("too big")
        said = p.stderr.read(100_000).decode(errors="replace").rsplit("\n", 1)[-1].split(" ", 1)
        if p.wait(15) != 0: raise ValueError("no answer")
    finally:
        if p.poll() is None: p.kill(); p.wait()
        p.stdout.close(); p.stderr.close()
    if said[0].startswith("3"):
        if len(said) < 2 or not said[1]: raise ValueError("goes nowhere")
        return b"", said[1].strip()
    return data, ""


def fetch(url):
    for _ in range(5):
        data, url = ask(url)
        if not url: return data
    raise ValueError("goes round and round")


def local(url):
    u = urllib.parse.urlsplit(url)
    if u.netloc not in ("", "localhost"): raise ValueError("not here")
    with open(os.open(urllib.parse.unquote(u.path), os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC), "rb") as f:
        if not stat.S_ISREG(os.fstat(f.fileno()).st_mode): raise ValueError("not a file")
        return f.read(MOST + 1)


def main(url, folder):
    data = local(url) if url.startswith("file://") else fetch(url)
    if len(data) > MOST: raise ValueError("too big")
    kind = "jpeg" if data[:3] == b"\xff\xd8\xff" else "png" if data[:8] == b"\x89PNG\r\n\x1a\n" else "webp" if data[:4] == b"RIFF" and data[8:12] == b"WEBP" else ""
    if not kind: raise ValueError("not a picture")
    os.makedirs(folder, exist_ok=True); to = f"{folder}/{hashlib.sha256(data).hexdigest()[:24]}.jpg"
    safe = ["-limit", "memory", "512MiB", "-limit", "disk", "512MiB"]
    if not os.path.exists(to):
        jpg = subprocess.run(["magick", *safe, f"{kind}:-[0]", "-alpha", "off", "-resize", "360x360^", "-gravity", "center", "-extent", "360x360", "-strip", "-quality", "88", "jpeg:-"], input=data, capture_output=True, check=True, timeout=15).stdout
        new = f"{to}.{secrets.token_hex(6)}"
        with open(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600), "wb") as f: f.write(jpg)
        os.replace(new, to)
    with open(to, "rb") as f: jpg = f.read()
    t = subprocess.run(["magick", *safe, "jpeg:-", "-resize", "120x120", "-depth", "8", "-colors", "24", "-format", "%c", "histogram:info:-"], input=jpg, capture_output=True, check=True, timeout=15).stdout.decode()
    print(json.dumps({"file": to, "colours": [[int(n), "#" + h.lower()] for n, h in re.findall(r"(\d+): \([^)]*\) #([0-9A-Fa-f]{6})", t)]}))


if __name__ == "__main__":
    try: main(*sys.argv[1:3])
    except (OSError, ValueError, TypeError, subprocess.SubprocessError) as e: sys.exit(f"cover: {e if isinstance(e, ValueError) else type(e).__name__}")
