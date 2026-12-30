#!/usr/bin/python3
"""What the extras of round3.js can't do in QML. One thing each, and the answer is JSON:
  gh OWNER/NAME…            stars and open issues
  coins CURRENCY ID…        prices from CoinGecko
  flight CALLSIGN           where it is now, from adsb.lol
  scores SPORT/LEAGUE       today's games, from ESPN
  sales MOST                games on sale, from CheapShark
  page ADDRESS FILE         a picture of a web page (Chromium, with nothing of yours in it)
  names FOLDER              better names for the files in it, from what's in them. Changes nothing
  rename                    does it: {"folder": …, "list": [{"from", "to", "key"}]} on stdin. Never over another file
  unrename                  the last one back
  printers | updates | health
  watch GEOMETRY PERCENT    says so when that part of the screen changes. The pictures stay in memory
Addresses go to curl as arguments, and what comes back is only data."""
import glob, html, json, os, re, shutil, subprocess, sys, tempfile, time, urllib.parse, zipfile
HOME = os.path.expanduser("~")
UNDO = HOME + "/.cache/lumen/renames.json"


class No(Exception):
    pass


def run(*a, limit=15, **k):
    try:
        return subprocess.run(a, capture_output=True, timeout=limit, stdin=subprocess.DEVNULL, **k)
    except (OSError, subprocess.TimeoutExpired):
        return None


def said(*a, **k):
    r = run(*a, **k)
    return r.stdout.decode("utf-8", "replace") if r and r.returncode == 0 else ""


def get(url):
    r = run("curl", "-sfL", "--proto", "=https", "--proto-redir", "=https", "--max-time", "12", "--max-filesize", "6000000", "-H", "Accept: application/json", "-A", "Lumen", "--", url)
    if not r or r.returncode:
        raise No("Not found" if r and r.returncode == 22 else "No answer")
    try:
        return json.loads(r.stdout)
    except ValueError:
        raise No("The answer made no sense")


def text(x, n=120):
    return re.sub(r"[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]+", " ", str(x if x is not None else ""))[:n].strip()


def gh(*repos):
    out = []
    for r in repos[:4]:
        if not re.fullmatch(r"[\w.-]{1,40}/[\w.-]{1,100}", r):
            raise No("Write it as owner/name")
        j = get("https://api.github.com/repos/" + r)
        out.append({"name": text(j["full_name"]), "stars": int(j["stargazers_count"]), "issues": int(j["open_issues_count"])})
    return {"list": out}


def coins(cur, *ids):
    ids = [i.lower() for i in ids if re.fullmatch(r"[A-Za-z0-9-]{1,40}", i)][:6]
    if not ids:
        raise No("Which coins?")
    j = get("https://api.coingecko.com/api/v3/simple/price?" + urllib.parse.urlencode({"ids": ",".join(ids), "vs_currencies": cur, "include_24hr_change": "true"}))
    return {"list": [{"id": i, "price": float(j[i][cur]), "change": float(j[i].get(cur + "_24h_change") or 0)} for i in ids if cur in j.get(i, {})], "missing": [i for i in ids if cur not in j.get(i, {})]}


def flight(call):
    call = re.sub(r"\s", "", call).upper()
    if not re.fullmatch(r"[A-Z0-9]{3,8}", call):
        raise No("Write its call sign, like KAL081")
    l = get("https://api.adsb.lol/v2/callsign/" + call).get("ac") or []
    if not l:
        return {"call": call, "up": False}
    a = l[0]; num = lambda k: a[k] if isinstance(a.get(k), (int, float)) else None
    return {"call": call, "up": True, "ground": a.get("alt_baro") == "ground", "feet": num("alt_baro"), "knots": num("gs"), "track": num("track"), "climb": num("baro_rate"), "type": text(a.get("t"), 12), "lat": num("lat"), "lon": num("lon"), "seen": num("seen")}


def scores(league):
    if not re.fullmatch(r"[a-z]+/[a-z0-9.-]+", league):
        raise No("No such league")
    out = []
    for e in get(f"https://site.api.espn.com/apis/site/v2/sports/{league}/scoreboard").get("events", [])[:40]:
        c = e["competitions"][0]; t = sorted(c["competitors"], key=lambda x: x.get("homeAway") != "home"); s = e["status"]["type"]
        if len(t) == 2:
            out.append({"home": text(t[0]["team"].get("shortDisplayName") or t[0]["team"].get("displayName"), 30), "away": text(t[1]["team"].get("shortDisplayName") or t[1]["team"].get("displayName"), 30),
                        "h": text(t[0].get("score"), 6), "a": text(t[1].get("score"), 6), "state": text(s.get("state"), 6), "note": text(s.get("shortDetail"), 30), "at": text(e.get("date"), 30)})
    return {"list": out}


def sales(most):
    j = get("https://www.cheapshark.com/api/1.0/deals?" + urllib.parse.urlencode({"storeID": 1, "upperPrice": int(most), "pageSize": 8, "sortBy": "DealRating", "onSale": 1}))
    return {"list": [{"name": text(d["title"], 80), "price": float(d["salePrice"]), "was": float(d["normalPrice"]), "off": round(float(d["savings"])), "steam": text(d.get("steamAppID"), 12) if str(d.get("steamAppID") or "").isdigit() else ""} for d in j[:8]]}


def page(url, out):
    if urllib.parse.urlsplit(url).scheme not in ("http", "https") or not urllib.parse.urlsplit(url).hostname:
        raise No("That's not a web address")
    exe = next((p for p in map(shutil.which, ("chromium", "google-chrome-stable", "brave")) if p), "")
    if not exe:
        raise No("This needs Chromium")
    os.makedirs(os.path.dirname(out), mode=0o700, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="lumen-page-") as d:
        shot = d + "/shot.png"
        run(exe, "--headless", "--disable-gpu", "--mute-audio", "--hide-scrollbars", "--no-first-run", "--disable-extensions", "--password-store=basic", "--user-data-dir=" + d + "/p", "--window-size=1280,1600", "--timeout=12000", "--screenshot=" + shot, url, limit=40)
        if not os.path.isfile(shot):
            raise No("The page didn't open")
        # a page that takes too long gives an empty picture. The one from before is better than that
        if said("magick", shot, "-resize", "64x80!", "-format", "%k", "info:").strip() == "1":
            raise No("The page stayed empty")
        shutil.move(shot, out)
    return {"file": out, "at": int(time.time())}


# ---------- names from what's in the files ----------
def words(s):
    """The first line that reads like a title"""
    for l in s.splitlines()[:60]:
        l = re.sub(r"^[#>*\-\s=]+", "", text(l, 200)).strip()
        if len(re.findall(r"[^\W\d_]", l)) >= 4 and len(re.findall(r"[^\W_]{2,}", l)) >= 2:
            return l
    return ""


def inside(p):
    e = os.path.splitext(p)[1].lower()
    if e == ".pdf":
        t = re.search(r"^Title:\s*(.+)$", said("pdfinfo", "--", p), re.M)
        return words(said("pdftotext", "-l", "1", "--", p, "-")) or (t[1] if t else "")
    if e in (".txt", ".md", ".org", ".rst"):
        with open(p, encoding="utf-8", errors="replace") as f:
            return words(f.read(8000))
    if e in (".html", ".htm"):
        with open(p, encoding="utf-8", errors="replace") as f:
            m = re.search(r"<title[^>]*>(.*?)</title>", f.read(100000), re.I | re.S)
        return html.unescape(m[1]) if m else ""
    if e in (".docx", ".odt", ".pptx"):
        with zipfile.ZipFile(p) as z:
            n = {".docx": "word/document.xml", ".odt": "content.xml", ".pptx": "ppt/slides/slide1.xml"}[e]
            if z.getinfo(n).file_size > 20_000_000:
                return ""
            x = z.read(n).decode("utf-8", "replace")
        return words(html.unescape(re.sub(r"<[^>]+>", "", re.sub(r"</(w:p|text:p|text:h|a:p)>", "\n", x))))
    if e in (".mp3", ".flac", ".ogg", ".opus", ".m4a"):
        try:
            t = {k.lower(): v for k, v in json.loads(said("ffprobe", "-v", "quiet", "-print_format", "json", "-show_format", "file:" + p))["format"]["tags"].items()}
        except (ValueError, KeyError):
            return ""
        return " - ".join(t[k] for k in ("artist", "title") if t.get(k)) if t.get("title") else ""
    if e in (".jpg", ".jpeg", ".png", ".webp"):
        m = re.match(r"(\d{4}):(\d\d):(\d\d) (\d\d):(\d\d)", said("magick", "identify", "-format", "%[EXIF:DateTimeOriginal]", p + "[0]"))
        if m:
            return "{}-{}-{} {}.{}".format(*m.groups())
        return words(said("tesseract", p, "-", "--psm", "3", limit=20))
    return ""


def clean(s):
    s = re.sub(r'[/\\:*?"<>|]+', " ", text(s, 300)); s = re.sub(r"\s+", " ", s).strip(" .-_")
    return s if len(s) <= 70 else s[:70].rsplit(" ", 1)[0].strip(" .-_")


def key(p):
    s = os.lstat(p)
    return f"{s.st_ino}-{s.st_size}-{s.st_mtime_ns}"


def names(folder):
    folder = os.path.realpath(os.path.expanduser(folder))
    if not os.path.isdir(folder):
        raise No("There's no such folder")
    if folder != HOME and not folder.startswith((HOME + "/", "/run/media/", "/mnt/", "/media/")) or "/." in folder[len(HOME):]:
        raise No("Only in your own folders")
    have = sorted(os.listdir(folder)); files = [n for n in have if not n.startswith(".") and os.path.isfile(f"{folder}/{n}") and not os.path.islink(f"{folder}/{n}")]
    used, out, same = {n.lower() for n in have}, [], 0
    for n in files[:200]:
        try:
            w = clean(inside(f"{folder}/{n}"))
        except (OSError, ValueError, KeyError, zipfile.BadZipFile):
            w = ""
        stem, ext = os.path.splitext(n)
        if not w or w.lower() == stem.lower() or re.fullmatch(re.escape(w.lower()) + r" \d+", stem.lower()):
            same += 1; continue
        new, i = w + ext.lower(), 2
        while new.lower() in used:
            new, i = f"{w} {i}{ext.lower()}", i + 1
        used.add(new.lower()); out.append({"from": n, "to": new, "key": key(f"{folder}/{n}")})
    return {"folder": folder, "list": out, "same": same, "more": max(0, len(files) - 200)}


def move(folder, a, b):
    """a gets the name b, unless something has it"""
    for n in (a, b):
        if not n or n in (".", "..") or "/" in n or "\0" in n:
            raise OSError("not a name")
    a, b = f"{folder}/{a}", f"{folder}/{b}"
    if os.path.lexists(b):
        raise FileExistsError(b)
    try:
        os.link(a, b, follow_symlinks=False)     # says no when it's there, also when it came a moment ago
    except FileExistsError:
        raise
    except OSError:                              # a stick can't do that
        os.rename(a, b); return
    os.unlink(a)


def rename():
    j = json.load(sys.stdin); folder, done, left = str(j["folder"]), [], 0
    os.makedirs(os.path.dirname(UNDO), exist_ok=True)

    def note():
        with open(os.open(UNDO + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
            json.dump({"folder": folder, "list": done}, f)
        os.replace(UNDO + ".new", UNDO)
    for x in j["list"][:200]:
        try:
            if key(f"{folder}/{x['from']}") != x["key"]:
                raise OSError("it changed")
            done.append({"from": x["from"], "to": x["to"]}); note()      # first written down, then done
            move(folder, x["from"], x["to"])
        except OSError:
            if done and done[-1]["from"] == x["from"]:
                done.pop(); note()
            left += 1
    return {"done": len(done), "left": left}


def unrename():
    try:
        with open(UNDO) as f:
            j = json.load(f)
    except (OSError, ValueError):
        raise No("There's nothing to put back")
    n = left = 0
    for x in reversed(j["list"]):
        try:
            move(j["folder"], x["to"], x["from"]); n += 1
        except OSError:
            left += 1
    os.remove(UNDO)
    return {"done": n, "left": left}


# ---------- the computer ----------
def printers():
    env = dict(os.environ, LC_ALL="C"); r = run("lpstat", "-p", "-d", env=env)
    if r is None:
        raise No("Printing isn't set up here. It needs CUPS")
    o, e = r.stdout.decode("utf-8", "replace"), r.stderr.decode("utf-8", "replace")
    if "Bad file descriptor" in e or "scheduler" in e.lower() or "Unable to connect" in e:
        raise No("The print service isn't running")
    d = re.search(r"system default destination: (\S+)", o)
    l = [{"name": m[1], "state": "Printing" if "now printing" in m[2] else "Switched off" if "disabled" in m[2] else "Ready", "main": bool(d and d[1] == m[1])} for m in re.finditer(r"^printer (\S+) (.*)$", o, re.M)]
    jobs = [{"id": m[1], "size": int(m[2]), "when": m[3]} for m in re.finditer(r"^(\S+-\d+)\s+\S+\s+(\d+)\s+(.+)$", said("lpstat", "-o", env=env), re.M)]
    return {"list": l, "jobs": jobs}


def updates():
    r = run("checkupdates", limit=90)
    if r is None:
        raise No("This needs checkupdates, from pacman-contrib")
    if r.returncode not in (0, 2):
        raise No("Couldn't ask for updates")
    first = lambda v: re.split(r"[.\-_+]", v.split(":")[-1])[0]
    l = [{"name": m[1], "was": m[2], "is": m[3], "big": first(m[2]) != first(m[3]), "restart": bool(re.match(r"linux(-(?!docs|api|tools)[a-z]+)?$|nvidia|systemd$|glibc$|amd-ucode|intel-ucode", m[1]))}
         for m in re.finditer(r"^(\S+) (\S+) -> (\S+)", r.stdout.decode("utf-8", "replace"), re.M)]
    return {"list": sorted(l, key=lambda x: (not x["restart"], not x["big"], x["name"]))}


def health():
    out = []; say = lambda level, name, why, what="": out.append({"level": level, "name": name, "why": why, "what": what})      # level: 0 fine, 1 look at it, 2 bad
    gb = lambda n: f"{n / 1e9:.0f} GB"
    for name, p in (("The disk", "/"), ("The disk with your files", HOME)):
        if p == HOME and shutil.disk_usage(HOME)[::2] == shutil.disk_usage("/")[::2]:      # one disk, also when it's cut up
            continue
        u = shutil.disk_usage(p); f = u.free / u.total
        if u.free < 5e9 or f < .04: say(2, f"{name} is almost full", f"Only {gb(u.free)} of {gb(u.total)} is left. Updates can fail and programs can lose what they save", "Empty the trash and look through your downloads")
        elif f < .12: say(1, f"{name} is getting full", f"{gb(u.free)} of {gb(u.total)} is left")
        else: say(0, f"{name} has room", f"{gb(u.free)} of {gb(u.total)} is free")
    with open("/proc/meminfo") as f:
        m = {l.split(":")[0]: int(l.split()[1]) * 1024 for l in f}
    left = m["MemAvailable"] / m["MemTotal"]
    if left < .08:
        big = said("ps", "-eo", "comm", "--sort=-rss").splitlines()[1:2]
        say(2 if left < .04 else 1, "Memory is nearly used up", "Things get slow, and Linux may close a program to get some back", f"{text(big[0], 30)} uses the most" if big else "")
    else: say(0, "There's enough memory", f"{gb(m['MemAvailable'])} of {gb(m['MemTotal'])} is free")
    bad = [l.split()[0] for a in ((), ("--user",)) for l in said("systemctl", *a, "--failed", "--plain", "--no-legend").splitlines() if l.strip()]
    if bad: say(1, "A service stopped working" if len(bad) == 1 else f"{len(bad)} services stopped working", ", ".join(text(b, 50) for b in bad[:4]) + ("" if len(bad) < 5 else " and more"), "A restart often helps. \"systemctl status NAME\" says why")
    else: say(0, "Every service works", "None of them failed since you started the computer")
    if not os.path.isdir("/usr/lib/modules/" + os.uname().release): say(1, "It wants a restart", "The kernel was updated while it was running, so new USB devices may not work until then")
    hot = []
    for z in glob.glob("/sys/class/thermal/thermal_zone*"):
        try:
            with open(z + "/type") as f, open(z + "/temp") as g:
                if re.search(r"pkg|cpu|k10|acpitz", f.read()): hot.append(int(g.read()) / 1000)
        except (OSError, ValueError):
            pass
    if hot:
        t = max(hot)
        if t >= 90: say(2, f"It's very hot, {t:.0f}°", "It slows itself down to cool off", "See that the vents are free, and what's using the processor")
        elif t >= 80: say(1, f"It's warm, {t:.0f}°", "Normal in a game, not when nothing is going on")
        else: say(0, f"It's cool enough, {t:.0f}°", "Up to about 80° is normal")
    load, n = os.getloadavg()[1], os.cpu_count() or 1
    if load > n: say(1, "The processor has more to do than it can", f"{load:.0f} things want to run at once, on {n} cores")
    with open("/proc/uptime") as f:
        up = float(f.read().split()[0]) / 86400
    if up > 21: say(1, f"It's been on for {up:.0f} days", "Updates only count after a restart")
    if not said("ip", "route", "show", "default").strip(): say(1, "It isn't connected to a network", "No Wi-Fi or cable gives it a way out", "Look at the Wi-Fi page")
    return {"list": sorted(out, key=lambda x: -x["level"])}


def pixels(geo):
    r = run("grim", "-s", "0.5", "-t", "ppm", "-g", geo, "-")
    if not r or r.returncode:
        raise No("Couldn't look at that part")
    m = re.match(rb"P6\s+(\d+)\s+(\d+)\s+255\s", r.stdout)
    return r.stdout[m.end():]


def differ(a, b):
    """How much of it is another colour now, in percent"""
    if len(a) != len(b):
        return 100
    px = range(0, len(a) - 2, 3)
    return 100 * sum(abs(a[i] - b[i]) + abs(a[i + 1] - b[i + 1]) + abs(a[i + 2] - b[i + 2]) > 60 for i in px) / max(1, len(px))


def watch(geo, percent):
    if not re.fullmatch(r"-?\d+,-?\d+ \d+x\d+", geo):
        raise No("No part was picked")
    first = pixels(geo); print(json.dumps({"on": True}), flush=True)
    while True:
        time.sleep(4); now = pixels(geo)
        if now != first and differ(first, now) >= float(percent):
            time.sleep(1.5)      # not the mouse passing by
            if differ(first, pixels(geo)) >= float(percent):
                return {"changed": True}


if __name__ == "__main__":
    able = {f.__name__: f for f in (gh, coins, flight, scores, sales, page, names, rename, unrename, printers, updates, health, watch)}
    try:
        if len(sys.argv) < 2 or sys.argv[1] not in able:
            sys.exit(__doc__)
        r = able[sys.argv[1]](*sys.argv[2:])
    except No as e:
        r = {"error": str(e)}
    except (OSError, ValueError, KeyError, TypeError, IndexError):
        r = {"error": "That didn't work"}
    print(json.dumps(r), flush=True)
