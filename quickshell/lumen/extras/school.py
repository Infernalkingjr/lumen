#!/usr/bin/python3
"""school.py: what the school extras ask of the computer. Lumen runs this.
  page LINK              the title, writers, website and date of a page, for a citation
  photos MM-DD YEAR DIR  pictures from that day in the years before YEAR
Answers with one line of JSON."""
import html, json, os, re, subprocess, sys, time
from html.parser import HTMLParser
from urllib.parse import urlparse


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.meta, self.title, self.data, self.inside, self.byline, self.when = {}, "", [], "", "", ""

    def handle_starttag(self, tag, attrs):
        a = {k: v or "" for k, v in attrs}
        if tag == "meta":
            k, v = (a.get("property") or a.get("name") or a.get("itemprop") or "").lower(), a.get("content", "").strip()
            if k and v: self.meta.setdefault(k, []).append(v)
        elif tag == "title" and not self.title: self.inside = "title"
        elif tag == "script" and a.get("type") == "application/ld+json": self.inside = "data"; self.data.append("")
        elif tag == "time" and a.get("datetime") and not self.when: self.when = a["datetime"]
        elif a.get("rel") == "author" and not self.byline: self.inside = "by"

    def handle_endtag(self, tag):
        if tag in ("title", "script", "a", "span"): self.inside = ""

    def handle_data(self, d):
        if self.inside == "title": self.title += d
        elif self.inside == "data": self.data[-1] += d
        elif self.inside == "by": self.byline += d


def day(s):
    m = re.search(r"(\d{4})[-/](\d{1,2})(?:[-/](\d{1,2}))?", s or "")
    if m and 1 <= int(m[2]) <= 12: return "%s-%02d" % (m[1], int(m[2])) + ("-%02d" % int(m[3]) if m[3] and 1 <= int(m[3]) <= 31 else "")
    m = re.match(r"\s*(\d{4})\s*$", s or "")
    return m[1] if m else ""


def read(text, url):
    p = Page()
    try: p.feed(text)
    except Exception: pass
    first = lambda *k: next((p.meta[x][0] for x in k if x in p.meta), "")
    title, site, when, who = first("citation_title", "og:title", "twitter:title"), first("og:site_name", "citation_journal_title", "application-name"), first("citation_publication_date", "citation_date", "article:published_time", "datepublished", "date", "dc.date", "pubdate"), []
    who = p.meta.get("citation_author") or p.meta.get("author") or p.meta.get("dc.creator") or []
    things = []
    for d in p.data:
        try: j = json.loads(d)
        except ValueError: continue
        for x in j if isinstance(j, list) else [j]:
            if isinstance(x, dict): things += [y for y in x["@graph"] if isinstance(y, dict)] if isinstance(x.get("@graph"), list) else [x]
    for x in things:
        t = x.get("@type"); t = t if isinstance(t, list) else [t]
        if not any(isinstance(k, str) and re.search("Article|BlogPosting|Report|WebPage", k) for k in t): continue
        title = title or str(x.get("headline") or ""); when = when or str(x.get("dateModified" if "wikipedia.org" in url else "datePublished") or "")
        a = x.get("author"); a = a if isinstance(a, list) else [a] if a else []
        if not who: who = [str(y.get("name") or "") if isinstance(y, dict) else str(y) for y in a]
        pub = x.get("publisher")
        if not site and isinstance(pub, dict): site = str(pub.get("name") or "")
    title = title or p.title
    clean = lambda s: re.sub(r"\s+", " ", html.unescape(s)).strip()
    title, site, host = clean(title), clean(site), re.sub(r"^www\.", "", urlparse(url).hostname or "")
    # "Title | Website" is the title of the tab, not of the text
    m = re.match(r"^(.{2,}?)\s+[|–—-]\s+([^|–—]{2,40})$", title)
    if m and site and re.sub(r"\W", "", m[2]).lower() in host.replace(".", "").replace("-", ""): site = m[2]
    if m and (m[2].lower() == site.lower() or (not site and re.sub(r"\W", "", m[2]).lower() in host.replace(".", "").replace("-", ""))): title, site = m[1], site or m[2]
    if not who and p.byline: who = [p.byline]
    names = []
    for w in who:
        for n in re.split(r"\s*;\s*|\s+and\s+|\s*,\s*(?=[A-Z][\w.'-]+\s+[A-Z])" if len(who) == 1 else r"\s*;\s*", clean(w)):
            n = re.sub(r"^by\s+", "", n, flags=re.I).strip()
            if n and "contributors" not in n.lower() and not re.match(r"^(https?:|@)", n) and n not in names: names.append(n[:100])
    return {"title": title[:400], "authors": names[:20], "site": (site or host)[:100], "day": day(when) or day(p.when), "url": url}


def page(url):
    if not re.match(r"^https?://[^\s/]+", url): return {"error": "That isn't a link to a website"}
    try:
        r = subprocess.run(["curl", "-sSL", "--proto", "=http,https", "--proto-redir", "=http,https", "--max-redirs", "6", "-m", "20", "--max-filesize", "8000000", "--compressed", "-A", "Mozilla/5.0 (X11; Linux) Lumen", "-w", "\n%{http_code} %{content_type}", "--", url], capture_output=True, timeout=30)
    except (OSError, subprocess.TimeoutExpired): return {"error": "Couldn't get that page"}
    if r.returncode: return {"error": "Couldn't get that page. Is the link right, and is there internet?"}
    body, _, tail = r.stdout.rpartition(b"\n"); code, _, kind = tail.decode("ascii", "replace").partition(" ")
    if not code.startswith("2"): return {"error": "The website didn't let it in (%s). Type it in yourself" % code}
    if "html" not in kind: return {"error": "That's a file, not a page. Type it in yourself"}
    m = re.search(r"charset=([\w-]+)", kind) or re.search(rb"charset=[\"']?([\w-]+)", body[:3000]); c = m[1] if m else "utf-8"
    try: text = body.decode(c if isinstance(c, str) else c.decode(), "replace")
    except LookupError: text = body.decode("utf-8", "replace")
    return read(text, url)


PICTURE = re.compile(r"\.(jpe?g|png|webp|heic|avif)$", re.I)
NAMED = re.compile(r"(?<!\d)(20\d\d|19[89]\d)[-_. ]?([01]\d)[-_. ]?([0-3]\d)(?!\d)")


def photos(md, year, folder):
    """The day in a picture's name counts first (IMG_20251229_…, 2025-12-29 …), then what the camera wrote in it, then the file's own time."""
    out = []
    for at, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if not d.startswith(".") and d.lower() not in ("wallpapers", "node_modules")]
        for f in files:
            if not PICTURE.search(f) or f.startswith("."): continue
            p = os.path.join(at, f); m = NAMED.search(f)
            if m and 1 <= int(m[2]) <= 12: d = "-".join(m.groups())
            else:
                try: st = os.stat(p); d = taken(p) or time.strftime("%Y-%m-%d", time.localtime(st.st_mtime))
                except OSError: continue
            if d[5:] == md and int(d[:4]) < year: out.append({"path": p, "year": int(d[:4])})
            if len(out) >= 400: break
    out.sort(key=lambda x: (-x["year"], x["path"]))
    return {"photos": out[:200]}


def taken(p):
    """The day a JPEG was taken: the first date in its EXIF part, which is always in the first 64 KB"""
    if not re.search(r"\.jpe?g$", p, re.I): return ""
    with open(p, "rb") as f: b = f.read(65536)
    i = b.find(b"Exif\0\0")
    m = re.search(rb"((?:19|20)\d\d):([01]\d):([0-3]\d) \d\d:\d\d:\d\d", b[i:]) if i >= 0 else None
    return b"-".join(m.groups()).decode() if m else ""


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["page"] and len(a) == 2: r = page(a[1])
    elif a[:1] == ["read"] and len(a) == 2: r = read(sys.stdin.read(), a[1])
    elif a[:1] == ["photos"] and len(a) == 4 and re.fullmatch(r"\d\d-\d\d", a[1]) and a[2].isdigit(): r = photos(a[1], int(a[2]), a[3])
    else: sys.exit(__doc__)
    print(json.dumps(r))
