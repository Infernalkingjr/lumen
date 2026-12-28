"""Turn an email into something safe to show.

Email HTML is written by strangers. The page gets a policy that allows no
scripts, no forms and no network, so opening a message tells the sender
nothing. Pictures from the internet load only when the user asks.
"""
import base64
import email.utils
import html as html_lib
import re
import urllib.parse
from datetime import datetime, timezone
from html.parser import HTMLParser


def payload(part):
    try:
        data = part.get_payload(decode=True)
    except Exception:
        data = None
    if data is None:
        inner = part.get_payload()
        data = inner[0].as_bytes() if isinstance(inner, list) and inner else str(inner or "").encode()
    return data


def text_of(part):
    charset = part.get_content_charset() or "utf-8"
    data = payload(part)
    for name in (charset, "utf-8", "cp949"):
        try:
            return data.decode(name)
        except (LookupError, UnicodeDecodeError):
            continue
    return data.decode("utf-8", "replace")


def leaves(message):
    """Every part that isn't a container; a forwarded email counts as one part."""
    if message.get_content_type() == "message/rfc822" or not message.is_multipart():
        yield message
        return
    for part in message.iter_parts():
        yield from leaves(part)


def is_file(part):
    return part.get_content_disposition() == "attachment" or part.get_content_type() == "message/rfc822"


def bodies(message):
    plain, html = [], []
    for part in leaves(message):
        if is_file(part):
            continue
        kind = part.get_content_type()
        if kind == "text/plain" and not part.get_filename():
            plain.append(text_of(part))
        elif kind == "text/html" and not part.get_filename():
            html.append(text_of(part))
    return "\n".join(plain), own_icons("\n".join(html))


def attachments(message):
    out = []
    for part in leaves(message):
        kind = part.get_content_type()
        inline_picture = kind.startswith("image/") and part.get("Content-ID") and not is_file(part)
        if is_file(part) or (part.get_filename() and not inline_picture) or (
                not kind.startswith(("text/", "image/", "multipart/")) and not inline_picture):
            out.append(part)
    return out


def file_name(part, index):
    name = str(part.get_filename() or "")
    name = re.sub(r"[\x00-\x1f\x7f/\\\u202a-\u202e\u2066-\u2069]", "_", name).strip(" .")
    if not name:
        name = "forwarded.eml" if part.get_content_type() == "message/rfc822" else f"attachment-{index + 1}"
    while len(name.encode()) > 200:
        name = name[1:]
    return name


def sent_date(message):
    try:
        stamp = email.utils.parsedate_to_datetime(str(message.get("Date")))
        return stamp if stamp.tzinfo else stamp.replace(tzinfo=timezone.utc)
    except (TypeError, ValueError, IndexError):
        return datetime.now(timezone.utc)


def leave(message):
    """Where the sender says to unsubscribe: {kind, address, where}, or None.

    Only ever a link for the user to choose. Pigeon doesn't visit it.
    """
    found = re.findall(r"<([^<>]+)>", re.sub(r"\s+", "", str(message.get("List-Unsubscribe", ""))))
    for address in found:
        parts = urllib.parse.urlsplit(address) if re.match(r"https?://[^/?#]", address, re.I) else None
        if parts and parts.hostname and "@" not in parts.netloc:
            return {"kind": "web", "address": address, "where": parts.hostname}
    for address in found:
        if re.match(r"mailto:[^@?]+@[^@?]+", address, re.I):
            return {"kind": "mail", "address": address, "where": urllib.parse.unquote(address[7:].split("?")[0])}
    return None


# Google's emails about shared files show a small file icon from Google's servers. These are Pigeon's own,
# so the icon shows without asking Google, even while pictures are hidden.
FILE_ICON = re.compile(r"""(?<![\w/:])(?:https?:)?//(?:drive-thirdparty\.googleusercontent\.com/\d+/type(?P<type>/[\w.+%/-]*)?|ssl\.gstatic\.com/docs/doclist/images/(?P<old>[\w./-]+?)\.(?:png|gif|svg))(?=["'\s)&?>]|$)(?:\?[^"'\s)>]*)?""", re.I)
# What the type has in it, the color, and the lines drawn on the page. The first that fits is used.
ICONS = [("folder", "#8a929a", None),
         ("pdf", "#d9534a", "M8 13h8M8 16.5h5"),
         ("spreadsheet|excel|csv|sheet", "#3f9b5f", "M8 12h8v6H8zM8 15h8M12 12v6"),
         ("presentation|powerpoint|slide", "#d99a2b", "M8 12.5h8v5H8z"),
         ("video|movie", "#c65b57", "M10.3 12.2v5.6l4.7-2.8z"),
         ("audio|music", "#c0587f", "M10 17V12l5-1v5M10 17a1.2 1.2 0 1 1-2.4 0 1.2 1.2 0 0 1 2.4 0M15 16a1.2 1.2 0 1 1-2.4 0 1.2 1.2 0 0 1 2.4 0"),
         ("image|photo|drawing", "#4c8fb8", "M7.5 17.5l3-4 2.2 2.6 1.5-1.7 2.3 3.1z"),
         ("zip|rar|7z|tar|compressed|archive", "#7d858d", "M12 10v1.5M12 13v1.5M12 16v1.5"),
         ("document|word|text|msword|rtf", "#4d7fc4", "M8 12h8M8 15h8M8 18h5"),
         ("", "#7d858d", "M8 13h8M8 16.5h5")]


def file_icon(kind):
    color, lines = next((color, lines) for words, color, lines in ICONS if re.search(words, kind, re.I))
    shape = (f'<path fill="{color}" d="M3 7a2 2 0 0 1 2-2h4.5l2 2H19a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>' if lines is None else
             f'<path fill="{color}" d="M7 2h7l5.5 5.5V20a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z"/><path fill="#fff" fill-opacity=".45" d="M14 2l5.5 5.5H14z"/>'
             f'<path fill="none" stroke="#fff" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" d="{lines}"/>')
    drawn = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="64" height="64">{shape}</svg>'
    return "data:image/svg+xml;base64," + base64.b64encode(drawn.encode()).decode()


def own_icons(html):
    return FILE_ICON.sub(lambda m: file_icon(urllib.parse.unquote(m["type"] or m["old"] or "")), html)


REMOTE = re.compile(r"""(?:\b(?:src|background|srcset)\s*=\s*["']?\s*|url\(\s*["']?\s*)(?:https?:)?//""", re.I)


def has_remote(html):
    return bool(REMOTE.search(html))


class TextOnly(HTMLParser):
    BLOCKS = {"p", "div", "br", "tr", "li", "h1", "h2", "h3", "h4", "table", "blockquote"}
    HIDDEN = {"style", "script", "title", "head"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out, self.hidden = [], 0

    def handle_starttag(self, tag, attrs):
        if tag in self.HIDDEN:
            self.hidden += 1
        if tag in self.BLOCKS:
            self.out.append("\n")

    def handle_endtag(self, tag):
        if tag in self.HIDDEN and self.hidden:
            self.hidden -= 1
        if tag == "body" or tag == "head":
            self.hidden = 0
        if tag in self.BLOCKS:
            self.out.append("\n")

    def handle_data(self, data):
        if not self.hidden:
            self.out.append(re.sub(r"\s+", " ", data))


def to_text(html):
    parser = TextOnly()
    try:
        parser.feed(html)
    except Exception:
        return re.sub(r"<[^>]+>", " ", html)
    lines = [re.sub(r"[ \xa0\u200b\u200c\u034f\ufeff\u00ad]+", " ", line).strip() for line in "".join(parser.out).split("\n")]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(lines)).strip()


LINK = re.compile(r"https?://[^\s<>\"']+[^\s<>\"'.,;:!?)\]]")


# A phone number: with a country code, with brackets, or three groups that end in four digits. Not dates, prices or order numbers.
PHONE = r"(?<![\w/+.\-])(?:\+\d{1,3}(?:[ .\-]?\(?\d{1,4}\)?){2,5}|\(\d{2,4}\) ?\d{3,4}[ .\-]\d{4}|\d{2,3}[ .\-]\d{3,4}[ .\-]\d{4})(?![\w/\-]|\.\d)"
WORTH_A_CLICK = re.compile(f"({LINK.pattern})|{PHONE}")


def plain_page(text, colors):
    out, last = [], 0
    for m in WORTH_A_CLICK.finditer(text):
        shown = html_lib.escape(m[0])
        number = "" if m[1] else re.sub(r"[^\d+]", "", m[0])
        if number and not 9 <= len(number.lstrip("+")) <= 15:
            continue
        # A number only fills in the Calls page.
        out += [html_lib.escape(text[last:m.start()]), f'<a href="{"tel:" + number if number else shown}">{shown}</a>']
        last = m.end()
    out.append(html_lib.escape(text[last:]))
    return "<pre>" + "".join(out) + "</pre>"


def color(colors, key, fallback):
    value = str(colors.get(key, ""))
    return value if re.fullmatch(r"#[0-9a-fA-F]{6}", value) else fallback


def is_simple(html):
    """A letter someone typed, rather than a designed page with its own colors."""
    return not re.search(r"(?i)<(?:style|table)\b|background-image|<body[^>]*(?:bgcolor|background)", html)


# The browser's own scrollbar is a white slab on a dark theme.
SCROLLBAR = "::-webkit-scrollbar{width:8px;height:8px}::-webkit-scrollbar-thumb{background:#80808080;border-radius:4px}::-webkit-scrollbar-track,::-webkit-scrollbar-corner{background:transparent}"


def page(message, images, colors):
    plain, html = bodies(message)
    remote = " https: http:" if images else ""
    policy = (f"default-src 'none'; img-src data:{remote}; style-src 'unsafe-inline'; "
              f"font-src data:; form-action 'none'; base-uri 'none'")
    head = (f'<!DOCTYPE html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="{policy}">'
            '<meta name="referrer" content="no-referrer">')
    if not html.strip():
        ink, paper, link = color(colors, "fg", "#222222"), "transparent" if colors.get("clear") else "#ffffff", color(colors, "accent", "#1a5fb4")
        return (head + f"<style>body{{margin:0;padding:4px 0 32px;background:{paper};color:{ink};"
                "font:15px/1.6 sans-serif}pre{font:inherit;white-space:pre-wrap;overflow-wrap:anywhere;margin:0;max-width:46em}"
                f"a{{color:{link}}}{SCROLLBAR}</style></head><body>" + plain_page(plain, colors) + "</body></html>")

    pictures = {}
    for part in leaves(message):
        cid = str(part.get("Content-ID", "")).strip().strip("<>")
        kind = part.get_content_type()
        if cid and re.fullmatch(r"image/(png|jpe?g|gif|webp|bmp)", kind):
            pictures[cid] = f"data:{kind};base64," + base64.b64encode(payload(part)).decode()
    html = re.sub(r"""cid:([^"'\s)>]+)""", lambda m: pictures.get(html_lib.unescape(m[1]), "data:,"), html, flags=re.I)
    # The policy above already blocks these; removing them keeps the page simple.
    html = re.sub(r"(?is)<script\b.*?</script\s*>|<(?:meta|base|link|iframe|object|embed)\b[^>]*>", "", html)
    html = re.sub(r"(?i)<!doctype[^>]*>|</?(?:html|head)\b[^>]*>", "", html)
    if colors.get("clear") and is_simple(html):
        ink, link = color(colors, "fg", "#222222"), color(colors, "accent", "#1a5fb4")
        # Typed emails still carry stray black text and white backgrounds.
        return (head + f"<style>html{{background:transparent;color:{ink}!important;font:15px/1.6 sans-serif}}"
                "body{margin:0;padding:4px 0 32px;overflow-wrap:break-word;max-width:46em}img{max-width:100%;height:auto}"
                f"*{{color:inherit!important;background:transparent!important}}a,a *{{color:{link}!important}}{SCROLLBAR}</style></head>" + html + "</html>")
    return (head + "<style>html{background:#fff;color:#222;font:15px/1.55 sans-serif}body{margin:0;padding:16px 24px 32px;"
            "overflow-wrap:break-word}img{max-width:100%}</style></head>" + html + "</html>")
