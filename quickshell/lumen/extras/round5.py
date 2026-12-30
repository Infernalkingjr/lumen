#!/usr/bin/python3
"""What the extras of round5.js can't do in QML. One thing each, and the answer is JSON:
  pages FILE                how many pages a PDF has, and how big each one is
  page FILE NUMBER OUT      a picture of one
  sign                      {"file", "page", "x", "y", "w", "strokes", "ink"} on stdin: a copy with it on there
  words FILE WORK NAMES     a copy of the picture in the folder WORK, the words in it, and which look private
  cover WORK FILE           {"boxes": [[x, y, w, h]…]} on stdin: a copy with those covered
  gif FILE FROM LENGTH SIDE ACROSS      a square piece of a video, small enough for a profile
  worlds                    Minecraft worlds on this computer
  map WORLD WIDTH HEIGHT ZOOM X Z OUT   a picture of one from above. It only reads
  leftovers                 what old packages take up. Changes nothing
  machines                  the virtual machines libvirt knows, and what they're doing
  start KIND UUID           starts one of those
Names and files go to programs as arguments, and what comes back is only data. Files can come from anybody: every kind of work has a
limit on memory and time (LIMITS), and what's packed only comes out up to a size."""
import glob, json, math, os, re, resource, shutil, struct, subprocess, sys, zlib
from array import array
HOME = os.path.expanduser("~")


class No(Exception):
    pass


def run(*a, limit=30, **k):
    try:
        return subprocess.run(a, capture_output=True, timeout=limit, stdin=subprocess.DEVNULL, env={**os.environ, "LC_ALL": "C.UTF-8"}, **k)
    except (OSError, subprocess.TimeoutExpired):
        return None


def said(*a, **k):
    r = run(*a, **k)
    return r.stdout.decode("utf-8", "replace") if r and r.returncode == 0 else ""


def at(path):
    path = os.path.abspath(os.path.expanduser(path))
    if not os.path.isfile(path):
        raise No("That file isn't there")
    return path


MB = 1 << 20
PACKED = 16 * MB


def inflate(b, wbits=15, most=PACKED):
    """What's packed in there, if that's not more than it should be"""
    d = zlib.decompressobj(wbits); out = d.decompress(b, most)
    if d.unconsumed_tail or not d.eof:
        raise ValueError("too big, or cut off")
    return out


PICTURES = {b"\x89PNG\r\n\x1a\n": "png", b"\xff\xd8\xff": "jpeg", b"GIF87a": "gif", b"GIF89a": "gif", b"BM": "bmp", b"II*\0": "tiff", b"MM\0*": "tiff"}


def kind(path):
    """What a picture is, by how it starts. ImageMagick would guess, and some of what it knows can read other files (SVG, MVG, PostScript)"""
    with open(path, "rb") as f:
        b = f.read(16)
    k = next((k for m, k in PICTURES.items() if b.startswith(m)), None) or ("webp" if b[:4] == b"RIFF" and b[8:12] == b"WEBP" else "avif" if b[4:12] == b"ftypavif" else "heic" if b[4:12] in (b"ftypheic", b"ftypmif1") else None)
    if not k:
        raise No("That isn't a picture")
    return k


def magick(*a, limit=60):
    return run("magick", "-limit", "memory", "1GiB", "-limit", "map", "1GiB", "-limit", "disk", "1GiB", "-limit", "area", "200MP", "-limit", "width", "20KP", "-limit", "height", "20KP", "-limit", "time", str(limit), *a, limit=limit + 5)


def fresh(path, word, end=None):
    """A name next to it that nothing has yet"""
    base, old = os.path.splitext(path)
    for n in range(1, 500):
        p = f"{base} {word}{'' if n == 1 else ' ' + str(n)}{end or old}"
        if not os.path.lexists(p):
            return p
    raise No("There are too many of those already")


# ---------- a PDF ----------
def boxes(path, page):
    """The part you see of a page, the part qpdf puts things on, and how it's turned"""
    t = said("pdfinfo", "-box", "-f", str(page), "-l", str(page), path)
    b = {k: tuple(map(float, v.split())) for k, v in re.findall(r"^Page\s+\d+ (\w+)Box:\s+(.+)$", t, re.M)}
    turn = re.search(r"^Page\s+\d+ rot:\s+(-?\d+)", t, re.M)
    if "Crop" not in b:
        raise No("That page can't be read")
    return b["Crop"], b.get("Trim", b["Crop"]), int(turn[1]) % 360 if turn else 0


def pages(path):
    path = at(path); t = said("pdfinfo", path); n = re.search(r"^Pages:\s+(\d+)", t, re.M)
    if not n:
        raise No("It has a password" if b"assword" in ((run("pdfinfo", path) or subprocess.CompletedProcess([], 1, b"", b"")).stderr or b"") else "That isn't a PDF that can be read")
    return {"file": path, "name": os.path.basename(path), "count": int(n[1])}


def page(path, number, out):
    path = at(path); (x0, y0, x1, y1), _, turn = boxes(path, int(number)); w, h = (x1 - x0, y1 - y0) if turn % 180 == 0 else (y1 - y0, x1 - x0)
    r = run("pdftoppm", "-cropbox", "-png", "-singlefile", "-f", number, "-l", number, "-scale-to", "1400", path, out)
    if not r or r.returncode:
        raise No("That page can't be shown")
    os.chmod(out + ".png", 0o600)
    return {"picture": out + ".png", "ratio": w / h}


def sign():
    j = json.load(sys.stdin); path = at(j["file"]); n = int(j["page"]); crop, trim, turn = boxes(path, n)
    cw, ch = crop[2] - crop[0], crop[3] - crop[1]
    # where the corner of the trim box is on the page as you see it, from its top left
    l, r, t, b = trim[0] - crop[0], crop[2] - trim[2], crop[3] - trim[3], trim[1] - crop[1]
    left, top = {0: (l, t), 90: (b, l), 180: (r, b), 270: (t, r)}[turn]
    tw, th = trim[2] - trim[0], trim[3] - trim[1]
    if turn % 180:
        cw, ch, tw, th = ch, cw, th, tw
    ink = [int(j["ink"][i:i + 2], 16) / 255 for i in (1, 3, 5)]; size = float(j["w"]) * cw; x, y = float(j["x"]) * cw - left, float(j["y"]) * ch - top
    c = [f"{ink[0]:.3f} {ink[1]:.3f} {ink[2]:.3f} RG {size * 0.013:.2f} w 1 J 1 j"]
    for s in j["strokes"][:200]:
        p = [(x + float(a) * size, th - y - float(d) * size) for a, d in s[:3000]]
        if len(p) == 1:
            p.append((p[0][0] + 0.1, p[0][1]))
        c.append(f"{p[0][0]:.2f} {p[0][1]:.2f} m " + " ".join(f"{a:.2f} {d:.2f} l" for a, d in p[1:]) + " S")
    body = "\n".join(c).encode(); obj = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>",
                                       f"<</Type/Page/Parent 2 0 R/MediaBox[0 0 {tw:.3f} {th:.3f}]/Resources<<>>/Contents 4 0 R>>".encode(), b"<</Length %d>>stream\n%s\nendstream" % (len(body), body)]
    pdf, spots = b"%PDF-1.4\n", []
    for i, o in enumerate(obj):
        spots.append(len(pdf)); pdf += b"%d 0 obj%s endobj\n" % (i + 1, o)
    table = len(pdf); pdf += b"xref\n0 5\n0000000000 65535 f \n" + b"".join(b"%010d 00000 n \n" % s for s in spots) + b"trailer<</Size 5/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % table
    # the signature is only ever in memory and in the finished file
    fd = os.memfd_create("signature"); os.write(fd, pdf); out = fresh(path, "signed")
    r = run("qpdf", path, "--overlay", f"/proc/self/fd/{fd}", f"--to={n}", "--from=1", "--", out, pass_fds=(fd,))
    if not r or r.returncode not in (0, 3) or not os.path.exists(out):
        raise No("It couldn't be signed. It may be locked against changes")
    return {"saved": out}


# ---------- private things in a picture ----------
PRIVATE = [re.compile(p, re.I) for p in (r"[^\s@]+@[^\s@]+\.\w{2,}", r"^\W*(https?://|www\.)\S+", r"^\W*\+?\(?\d[\d\-.()/ ]{6,}\W*$", r"^\W*@\w{2,}", r"^\W*\d{1,3}(\.\d{1,3}){3}\W*$", r"^\W*[A-Z]{2}\d{2}[A-Z0-9]{8,}\W*$")]


def plain(s):
    return re.sub(r"^\W+|\W+$|['’]s\W*$", "", s.lower())


def words(path, work, names):
    path = at(path); os.makedirs(work, 0o700, exist_ok=True); copy = work + "/picture.png"
    r = magick(kind(path) + ":" + path + "[0]", "-auto-orient", "-strip", "png:" + copy)
    if not r or r.returncode:
        raise No("That picture can't be read, or it's too big")
    os.chmod(copy, 0o600); size = said("magick", "identify", "-format", "%w %h", "png:" + copy).split(); secret = [[plain(w) for w in n.split()] for n in names.split(",") if n.strip()]
    out = []; langs = [l for l in said("tesseract", "--list-langs").split("\n")[1:] if l in ("eng", "kor", "deu", "fra", "spa")]
    for line in said("tesseract", copy, "-", "-l", "+".join(langs or ["eng"]), "--psm", "11", "tsv", limit=90).split("\n")[1:]:
        f = line.split("\t")
        if len(f) == 12 and f[11].strip() and float(f[10]) > 25:
            out.append({"box": [int(v) for v in f[6:10]], "text": f[11].strip()[:80], "line": f[1:5], "on": any(p.search(f[11].strip()) for p in PRIVATE)})
    out = out[:1500]
    for i, w in enumerate(out):
        for s in secret:
            if s and all(i + k < len(out) and plain(out[i + k]["text"]) == p for k, p in enumerate(s)):
                for k in range(len(s)):
                    out[i + k]["on"] = True
    # a number in groups: 010 1234 5678
    for i, w in enumerate(out):
        k = i; digits = 0
        while k < len(out) and out[k]["line"][:3] == w["line"][:3] and re.fullmatch(r"[+(]?\d[\d\-.()]*", out[k]["text"]):
            digits += len(re.sub(r"\D", "", out[k]["text"])); k += 1
        if digits >= 9 and k - i > 1:
            for m in range(i, k):
                out[m]["on"] = True
    for w in out:
        del w["line"]
    return {"picture": copy, "w": int(size[0]), "h": int(size[1]), "words": out}


def cover(work, path):
    path = at(path); copy = at(work + "/picture.png"); j = json.load(sys.stdin); W, H = map(int, said("magick", "identify", "-format", "%w %h", "png:" + copy).split()); draw = []
    for x, y, w, h in j["boxes"][:2000]:
        x0, y0, x1, y1 = max(0, int(x)), max(0, int(y)), min(W, int(x + w)), min(H, int(y + h))
        if x1 <= x0 or y1 <= y0:
            continue
        # one flat colour, from what's around it: blurred words can be read again, these can't
        c = said("magick", "png:" + copy, "-crop", f"{x1 - x0}x{y1 - y0}+{x0}+{y0}", "+repage", "-resize", "1x1!", "-format", "%[pixel:p{0,0}]", "info:").strip()
        draw += ["-fill", c if re.fullmatch(r"[\w(),.%# ]{2,60}", c) else "gray", "-draw", f"rectangle {x0},{y0} {x1},{y1}"]
    if not draw:
        raise No("Nothing is picked")
    out = fresh(path, "covered", ".png"); r = magick("png:" + copy, "-alpha", "off", *draw, "png:" + out)
    if not r or r.returncode:
        raise No("It couldn't be saved")
    return {"saved": out}


# ---------- a video as a profile picture ----------
def gif(path, start, length, side, across):
    path = at(path); start, length, across = max(0, float(start)), max(0.5, min(10, float(length))), max(0, min(1, float(across))); os.makedirs(HOME + "/Pictures", exist_ok=True)
    out = fresh(HOME + "/Pictures/" + os.path.splitext(os.path.basename(path))[0], "profile", ".gif"); part = out + ".part"
    try:
        for size, rate in ((int(side), 20), (int(side), 12), (int(side) * 3 // 4, 12), (int(side) // 2, 10)):
            r = run("ffmpeg", "-v", "error", "-nostdin", "-y", "-ss", str(start), "-t", str(length), "-protocol_whitelist", "file", "-format_whitelist", "mov,mp4,m4a,3gp,3g2,mj2,matroska,webm,avi,flv,ogg,mpegts,gif", "-i", "file:" + path, "-an", "-vf",
                    f"crop='min(iw,ih)':'min(iw,ih)':'(iw-ow)*{across}':'(ih-oh)*{across}',fps={rate},scale={size}:{size}:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4",
                    "-f", "gif", part, limit=120)
            if not r or r.returncode or not os.path.getsize(part):
                raise No("There's no video in that, or not at that moment")
            if os.path.getsize(part) <= 8000000:
                break
        os.rename(part, out)
    finally:
        if os.path.exists(part):
            os.remove(part)
    return {"saved": out, "size": os.path.getsize(out), "side": size}


# ---------- a Minecraft world ----------
def nbt(b):
    """Just what's needed of the format: names, numbers, lists. Long arrays stay as bytes"""
    i = 0
    num = {1: ">b", 2: ">h", 3: ">i", 4: ">q", 5: ">f", 6: ">d"}; wide = {1: 1, 2: 2, 3: 4, 4: 8, 5: 4, 6: 8}

    def text():
        nonlocal i
        n = b[i] << 8 | b[i + 1]; i += 2 + n
        return b[i - n:i].decode("utf-8", "replace")

    def one(t, deep=0):
        nonlocal i
        if deep > 60:
            raise ValueError("too deep")
        if t in num:
            i += wide[t]
            return struct.unpack_from(num[t], b, i - wide[t])[0]
        if t == 8:
            return text()
        if t == 10:
            d = {}
            while b[i]:
                k = b[i]; i += 1; name = text(); d[name] = one(k, deep + 1)
            i += 1
            return d
        n = struct.unpack_from(">i", b, i + (t == 9))[0]
        if n < 0 or n > 5000000:
            raise ValueError("odd length")
        if t == 9:
            k = b[i]; i += 5
            return [one(k, deep + 1) for _ in range(n)] if k else []
        i += 4; w = {7: 1, 11: 4, 12: 8}[t] * n; i += w
        return b[i - w:i]
    t = b[0]; i = 1; text()
    return one(t)


# the first word that's in a block's name says its colour
BLOCKS = [("deepslate", 0x55555c), ("grass_block", 0x79a953), ("snow", 0xf4f8fb), ("powder_snow", 0xeef4f8), ("blue_ice", 0x7fa9f2), ("ice", 0xa6c4f4), ("water", 0x3f63c4), ("kelp", 0x3f63c4), ("seagrass", 0x3f63c4), ("bubble", 0x3f63c4), ("lava", 0xe0631a),
          ("cherry_leaves", 0xf0b6cf), ("azalea", 0x6f8f35), ("spruce_leaves", 0x3f6244), ("birch_leaves", 0x7d9f54), ("jungle_leaves", 0x3d9418), ("dark_oak_leaves", 0x3c6b1c), ("pale_oak_leaves", 0x9aa19a), ("mangrove_leaves", 0x5c8f2b), ("leaves", 0x4d8030),
          ("red_sand", 0xbf6722), ("sandstone", 0xd9cc9a), ("soul", 0x51402f), ("sand", 0xdccf9f), ("gravel", 0x857f7e), ("clay", 0xa1a6b3), ("mud", 0x3d3a3e), ("moss", 0x5a6e2d), ("mycelium", 0x6f6265), ("podzol", 0x5c4119), ("dirt_path", 0x94793f), ("farmland", 0x6b4a2c), ("dirt", 0x866043),
          ("netherrack", 0x6f3231), ("basalt", 0x4d4c50), ("blackstone", 0x2b252c), ("obsidian", 0x14101e), ("end_stone", 0xdcdfa0), ("prismarine", 0x64a09a), ("quartz", 0xece6df), ("tuff", 0x6c6d66), ("copper", 0xb8694d), ("amethyst", 0x8661bf),
          ("white", 0xe8ecec), ("light_gray", 0x96968e), ("gray", 0x4a4f52), ("black", 0x1a1b20), ("brown", 0x6f4527), ("red", 0xa02a25), ("orange", 0xe07a1c), ("yellow", 0xf0bd2b), ("lime", 0x6cb21a), ("green", 0x566e1c), ("cyan", 0x158891), ("light_blue", 0x3baeda), ("blue", 0x35399d), ("purple", 0x7a2aac), ("magenta", 0xbd44b3), ("pink", 0xee8cad),
          ("spruce", 0x735531), ("birch", 0xc1af79), ("jungle", 0xa07451), ("acacia", 0xa95b33), ("dark_oak", 0x432b14), ("mangrove", 0x763631), ("cherry", 0xe3b3ad), ("bamboo", 0xc3ad50), ("crimson", 0x653147), ("warped", 0x2b6963), ("oak", 0xa2834f), ("hay", 0xa88b0d), ("pumpkin", 0xc57818), ("melon", 0x71921f), ("cactus", 0x567f2b), ("wheat", 0xb5a24a), ("torch", 0xf5c55a),
          ("bricks", 0x97624f), ("terracotta", 0x985e43), ("cobble", 0x7f7f7f), ("stone", 0x7d7d7d), ("andesite", 0x888889), ("diorite", 0xbcbcbc), ("granite", 0x956756), ("calcite", 0xdfe0dc), ("glass", 0xb0d0dc), ("gold", 0xf6d03d), ("iron", 0xdcdcdc), ("diamond", 0x62ede4), ("emerald", 0x2acb58)]
NOTHING = re.compile(r"air$|^barrier|^light$|_carpet_x")
PLANTS = re.compile(r"short_grass|tall_grass|fern|flower|dandelion|poppy|tulip|orchid|bluet|daisy|allium|bush|sapling|vine|litter|petals|clover|roots|eyeblossom")


def colour(name, kept={}):
    n = name.split(":")[-1]
    if n not in kept:
        c = 0x79a953 if PLANTS.search(n) else next((c for w, c in BLOCKS if w in n), 0x8a8a86)
        if n in ("light_blue_wool", "light_blue_concrete"):
            c = 0x3baeda
        if len(kept) > 20000:
            kept.clear()
        kept[n] = c
    return kept[n]


def places():
    for d in ("~/.minecraft/saves/*", "~/.local/share/PrismLauncher/instances/*/*minecraft/saves/*", "~/.var/app/org.prismlauncher.PrismLauncher/data/PrismLauncher/instances/*/*minecraft/saves/*", "~/.local/share/ModrinthApp/profiles/*/saves/*"):
        for p in glob.glob(os.path.expanduser(d)):
            if os.path.isfile(p + "/level.dat"):
                yield p


def region(world):
    return next((world + d for d in ("/dimensions/minecraft/overworld/region", "/region") if glob.glob(world + d + "/r.*.mca")), None)


def worlds():
    out = []
    for p in sorted(places(), key=lambda p: -os.path.getmtime(p + "/level.dat"))[:60]:
        r = region(p)
        if not r:
            continue
        try:
            with open(p + "/level.dat", "rb") as f:
                d = nbt(inflate(f.read(PACKED), 31))["Data"]
            if not isinstance(d, dict):
                d = {}
        except Exception:      # any kind of broken
            d = {}
        name = re.sub("§.", "", str(d.get("LevelName") or os.path.basename(p))[:200])[:60]; x = z = 0
        try:
            spot = (d.get("Player") or {}).get("Pos") or []; s = d.get("spawn"); xz = [spot[0], spot[2]] if len(spot) == 3 else [d.get("SpawnX", 0), d.get("SpawnZ", 0)]
            if isinstance(s, dict) and len(s.get("pos", b"")) == 12 and len(spot) != 3:
                q = struct.unpack(">3i", s["pos"]); xz = [q[0], q[2]]
            x, z = (max(-30000000, min(30000000, int(v))) for v in xz)
        except Exception:
            pass
        out.append({"path": p, "name": name, "x": x, "z": z})
    return {"list": out}


def tops(c, low_first):
    """For each of the 256 columns of a chunk: the colour of the block on top, its height, and how deep the water is"""
    maps = c.get("Heightmaps", {}); data = maps.get("WORLD_SURFACE") or maps.get("MOTION_BLOCKING"); floor = maps.get("OCEAN_FLOOR"); secs = {s["Y"]: s.get("block_states") for s in c.get("sections", []) if s.get("block_states")}
    if not data or not secs:
        return None
    n = len(data) // 8; bits = 64 // math.ceil(256 / n); per = 64 // bits; mask = (1 << bits) - 1; a = struct.unpack(f">{n}Q", data); f = struct.unpack(f">{n}Q", floor) if floor and len(floor) == len(data) else None
    base = c.get("yPos", low_first) * 16; cache = {}; out = array("i"), array("i"), array("i")
    for k in range(256):
        y = (a[k // per] >> (k % per * bits) & mask) + base - 1; name = "air"; tries = 0
        while y >= base and tries < 6:
            sy = y >> 4
            if sy not in cache:
                s = secs.get(sy); pal = [p.get("Name", "air") if isinstance(p, dict) else str(p) for p in s["palette"]] if s else ["air"]; d = s.get("data") if s else None
                w = max(4, (len(pal) - 1).bit_length()); cache[sy] = pal, struct.unpack(f">{len(d) // 8}Q", d) if d else None, w, 64 // w, (1 << w) - 1
            pal, d, w, p, m = cache[sy]; i = (y & 15) << 8 | k; v = d[i // p] >> (i % p * w) & m if d else 0; name = pal[v] if v < len(pal) else "air"
            if not NOTHING.search(name.split(":")[-1]):
                break
            y -= 1; tries += 1
        deep = max(0, y - ((f[k // per] >> (k % per * bits) & mask) + base - 1)) if f else 0
        out[0].append(colour(name)); out[1].append(y); out[2].append(deep if "water" in name or "kelp" in name or "seagrass" in name else 0)
    return out


def picture(path, w, h, rows):
    def part(k, d):
        return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    raw = zlib.compress(b"".join(b"\0" + r for r in rows), 6); tmp = path + ".part"
    with open(tmp, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", raw) + part(b"IEND", b""))
    os.replace(tmp, path)


def chart(world, w, h, zoom, x, z, out):
    r = region(os.path.realpath(world)) if os.path.realpath(world) in [os.path.realpath(p) for p in places()] else None
    if not r:
        raise No("That world isn't there")
    os.nice(10); w, h, zoom = min(7680, int(w)), min(4320, int(h)), max(2, min(32, int(zoom))); cols, rows = -(-w // zoom), -(-h // zoom); x0, z0 = int(float(x)) - cols // 2, int(float(z)) - rows // 2
    land = {}; heads = {}; files = {}
    for cz in range((z0 - 1) >> 4, ((z0 + rows) >> 4) + 1):
        for cx in range(x0 >> 4, ((x0 + cols) >> 4) + 1):
            k = (cx >> 5, cz >> 5)
            if k not in files:
                try:
                    files[k] = open(f"{r}/r.{k[0]}.{k[1]}.mca", "rb"); heads[k] = files[k].read(4096)
                except OSError:
                    files[k] = None
            if not files[k]:
                continue
            o = ((cx & 31) + (cz & 31) * 32) * 4; spot = int.from_bytes(heads[k][o:o + 3], "big")
            if not spot:
                continue
            try:
                f = files[k]; f.seek(spot * 4096); n, how = struct.unpack(">IB", f.read(5)); b = f.read(min(n - 1, 8000000)); c = nbt(inflate(b) if how == 2 else inflate(b, 31) if how == 1 else b if how == 3 else b"")
                if t := tops(c, -4):
                    land[cx, cz] = t
            except Exception:      # broken, or more in it than fits: that part stays empty
                continue
    if not land:
        raise No("Nobody has been there yet, or the world is from before 1.18")
    lines = []; empty = (24, 26, 32)
    for j in range(rows):
        line = bytearray(); bz = z0 + j
        for i in range(cols):
            bx = x0 + i; t = land.get((bx >> 4, bz >> 4))
            if not t:
                line += bytes(empty) * zoom; continue
            q = (bz & 15) << 4 | bx & 15; c, y, deep = t[0][q], t[1][q], t[2][q]; a, g, b = c >> 16, c >> 8 & 255, c & 255; u = land.get((bx >> 4, (bz - 1) >> 4)); up = u[1][((bz - 1) & 15) << 4 | bx & 15] if u else y
            s = 1.06 - min(deep, 22) * 0.022 if deep else 1 + max(-0.2, min(0.2, (y - up) * 0.09)) + max(-0.12, min(0.16, (y - 70) * 0.0022))
            line += bytes((min(255, int(a * s)), min(255, int(g * s)), min(255, int(b * s)))) * zoom
        lines += [bytes(line[:w * 3])] * zoom
    os.makedirs(os.path.dirname(out), exist_ok=True); picture(out, w, h, lines[:h])
    return {"picture": out, "chunks": len(land)}


# ---------- the computer ----------
def big(t):
    m = re.fullmatch(r"([\d.,]+)\s*([KMGT]?)i?B?", t.strip())
    return int(float(m[1].replace(",", ".")) * 1024 ** " KMGT".index(m[2] or " ")) if m else 0


def leftovers():
    j = {"cache": None, "free": 0, "files": 0, "tool": bool(shutil.which("paccache")), "alone": [], "news": []}
    d = (re.search(r"^CacheDir\s*=\s*(\S+)", said("sh", "-c", "cat /etc/pacman.conf"), re.M) or [0, "/var/cache/pacman/pkg"])[1]
    try:
        j["cache"] = sum(e.stat().st_size for e in os.scandir(d) if e.is_file())
    except OSError:
        pass
    m = re.search(r"(\d+) candidates \(disk space saved: ([^)]+)\)", said("paccache", "-d", "--nocolor"))
    if m:
        j["files"], j["free"] = int(m[1]), big(m[2])
    names = said("pacman", "-Qdtq").split()
    for b in said("pacman", "-Qi", *names).split("\n\n") if names else []:
        f = {k.strip(): v for k, v in re.findall(r"^(\w[\w ]*?)\s*: (.*)$", b, re.M)}
        if f.get("Name"):
            j["alone"].append({"name": f["Name"], "about": f.get("Description", "")[:160], "size": big(f.get("Installed Size", ""))})
    j["alone"].sort(key=lambda p: -p["size"]); j["news"] = [l for l in said("pacdiff", "-o").split("\n") if l.startswith("/")][:60]
    return j


VIRSH = {"yours": "qemu:///session", "system": "qemu:///system"}
UUID = re.compile(r"[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")


def machines():
    """The ones libvirt knows. Nothing is looked for in folders, and no file is ever run"""
    out = []; here = bool(shutil.which("virsh"))
    for k, uri in VIRSH.items() if here else ():
        for l in said("virsh", "-c", uri, "list", "--all", "--uuid", "--name", limit=8).split("\n"):
            u, _, n = l.strip().partition(" ")
            if UUID.fullmatch(u):
                out.append({"kind": k, "id": u, "name": n.strip()[:200], "state": said("virsh", "-c", uri, "domstate", "--domain", u, limit=8).strip() or "unknown"})
    return {"here": here, "list": out}


def start(kind, uuid):
    if kind not in VIRSH or not any(m["kind"] == kind and m["id"] == uuid for m in machines()["list"]):
        raise No("There's no machine like that")
    r = run("virsh", "-c", VIRSH[kind], "start", "--domain", uuid, limit=40)
    if not r or r.returncode:
        raise No((r.stderr.decode("utf-8", "replace").strip().split("\n")[-1][:160] if r else "") or "It didn't start")
    if shutil.which("virt-viewer"):
        subprocess.Popen(["virt-viewer", "-c", VIRSH[kind], "--wait", "--", uuid], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return {"started": True}


# memory and seconds of work, for it and what it starts. Starting a machine has none: that keeps running
LIMITS = {**dict.fromkeys(("pages", "page", "sign", "words", "cover", "gif"), (6144, 240)), "worlds": (1024, 60), "map": (1536, 150)}

if __name__ == "__main__":
    able = {f.__name__: f for f in (pages, page, sign, words, cover, gif, worlds, leftovers, machines, start)} | {"map": chart}
    try:
        if len(sys.argv) < 2 or sys.argv[1] not in able:
            sys.exit(__doc__)
        if sys.argv[1] in LIMITS:
            m, t = LIMITS[sys.argv[1]]; resource.setrlimit(resource.RLIMIT_AS, (m * MB, m * MB)); resource.setrlimit(resource.RLIMIT_CPU, (t, t + 5)); resource.setrlimit(resource.RLIMIT_FSIZE, (2048 * MB, 2048 * MB))
        r = able[sys.argv[1]](*sys.argv[2:])
    except No as e:
        r = {"error": str(e)}
    except MemoryError:
        r = {"error": "That's too big"}
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError, ArithmeticError, struct.error):
        r = {"error": "That didn't work"}
    print(json.dumps(r), flush=True)
