"""Show an attachment without opening it in another program.

Everything becomes a page with the same rules as an email: no scripts and no
network, drawn in the browser engine's sandbox. Anything else is only saved.
"""
import base64
import html
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from . import render
from .account import PigeonError

PICTURE = re.compile(r"image/(?:png|jpe?g|gif|webp|bmp)")
TEXT = re.compile(r"text/(?:plain|csv|markdown|calendar|x-[\w-]+)|application/(?:json|xml|x-yaml|toml)")
ENDINGS = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp", ".pdf": "application/pdf",
           ".txt": "text/plain", ".md": "text/plain", ".csv": "text/plain", ".json": "text/plain", ".log": "text/plain"}
BIG = 20 * 1024 * 1024
PAGES = 12


def kind_of(kind, name):
    """Many programs send everything as octet-stream, so then the name decides."""
    return ENDINGS.get(Path(name).suffix.lower(), kind) if kind in ("application/octet-stream", "application/binary") else kind


def shows(kind, name, size):
    kind = kind_of(kind, name)
    return size <= BIG and bool(PICTURE.fullmatch(kind) or TEXT.fullmatch(kind) or kind == "application/pdf" and shutil.which("pdftoppm"))


def pdf_pages(data):
    with tempfile.TemporaryDirectory(prefix="pigeon-") as folder:
        try:
            subprocess.run(["pdftoppm", "-q", "-jpeg", "-scale-to", "1500", "-l", str(PAGES + 1), "-", folder + "/p"], input=data, timeout=25,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except (OSError, subprocess.TimeoutExpired):
            pass
        pages = [p.read_bytes() for p in sorted(Path(folder).glob("p*.jpg"))]
    if not pages:
        raise PigeonError("This PDF can't be shown here. Save it instead.")
    return pages


def page(kind, name, data, colors):
    if not shows(kind, name, len(data)):
        raise PigeonError("Pigeon can't show this kind of file. Save it instead.")
    kind = kind_of(kind, name)
    ink, link = render.color(colors, "fg", "#222222"), render.color(colors, "accent", "#1a5fb4")
    head = ('<!DOCTYPE html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; '
            'img-src data:; style-src \'unsafe-inline\'; form-action \'none\'; base-uri \'none\'">'
            f"<style>body{{margin:0;background:transparent;color:{ink};font:14px/1.6 sans-serif}}pre{{font:13px/1.55 monospace;white-space:pre-wrap;"
            f"overflow-wrap:anywhere;margin:0}}a{{color:{link}}}img{{display:block;max-width:100%;margin:0 auto 12px;border-radius:8px}}{render.SCROLLBAR}</style></head><body>")
    if TEXT.fullmatch(kind):
        text = data[:400_000].decode("utf-8", "replace").lstrip("\ufeff")
        return head + "<pre>" + html.escape(text) + ("\n…" if len(data) > 400_000 else "") + "</pre></body></html>"
    pictures = [(kind, data)] if PICTURE.fullmatch(kind) else [("image/jpeg", p) for p in pdf_pages(data)]
    more = "<p>…</p>" if kind == "application/pdf" and len(pictures) > PAGES else ""
    return head + "".join(f'<img src="data:{k};base64,{base64.b64encode(d).decode()}">' for k, d in pictures[:PAGES]) + more + "</body></html>"
