"""Web requests for the connectors.

Error messages never include the address, because some services put the key in it.
"""
import http.client
import ipaddress
import json
import re
import socket
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser

from ..account import PigeonError

AGENT = "Pigeon/0.2"
LIMIT = 6 * 1024 * 1024


def public_only(url):
    """Saved pages and feeds are on the web, never on this computer or the home network."""
    parts = urllib.parse.urlsplit(url)
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise PigeonError("Use an address that starts with https://")
    try:
        found = {info[4][0] for info in socket.getaddrinfo(parts.hostname, parts.port or 443, type=socket.SOCK_STREAM)}
    except (OSError, ValueError):
        raise PigeonError("That website can't be found. Check the address and the internet.") from None
    if not all(ipaddress.ip_address(a.split("%")[0]).is_global for a in found):
        raise PigeonError("That address is on this computer or the home network, so Pigeon won't open it.")


class Careful(urllib.request.HTTPRedirectHandler):
    def __init__(self, follow):
        self.follow = follow

    def redirect_request(self, request, fp, code, message, headers, address):
        if not self.follow:  # A key must not travel to wherever a redirect points.
            return None
        public_only(address)
        return super().redirect_request(request, fp, code, message, headers, address)


def send(request, follow, timeout):
    """The one place that touches the network. The tests replace it."""
    opener = urllib.request.build_opener(Careful(follow))
    with opener.open(request, timeout=timeout) as reply:
        return reply.read(LIMIT + 1), reply.headers.get_content_charset() or ""


def explain(who, error):
    if error.code in (401, 403):
        return f"{who} said no. The key may be wrong or missing a permission."
    if error.code == 404:
        return f"{who} couldn't find that."
    if error.code == 429:
        return f"{who} is getting too many questions. Try again in a few minutes."
    return f"{who} had a problem (error {error.code})."


def fetch(url, who="The website", headers=None, data=None, method=None, follow=False, timeout=20):
    request = urllib.request.Request(url, data=data, method=method, headers={"User-Agent": AGENT, **(headers or {})})
    try:
        body, charset = send(request, follow, timeout)
    except urllib.error.HTTPError as error:
        problem = explain(who, error)
        error.close()
        raise PigeonError(problem) from None
    except (OSError, ValueError, http.client.HTTPException):
        raise PigeonError(f"{who} didn't answer. Check the internet and try again.") from None
    if len(body) > LIMIT:
        raise PigeonError(f"{who} sent too much to read.")
    return body, charset


def web(url, who="The website"):
    """A public page or feed the user saved."""
    public_only(url)
    return fetch(url, who, follow=True)


def api(url, who, params=None, headers=None, body=None, form=None, method=None):
    """Ask a service and read its JSON."""
    if params:
        url += "?" + urllib.parse.urlencode({k: v for k, v in params.items() if v not in ("", None)})
    headers, data = dict(headers or {}), None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    elif form is not None:
        data = urllib.parse.urlencode(form).encode()
    raw, _ = fetch(url, who, headers, data, method)
    if not raw.strip():
        return {}
    try:
        return json.loads(raw)
    except ValueError:
        raise PigeonError(f"{who} sent something Pigeon can't read.") from None


def quote(text):
    return urllib.parse.quote(str(text), safe="")


def text_of(body, charset):
    for name in (charset, "utf-8"):
        try:
            return body.decode(name)
        except (LookupError, UnicodeDecodeError, ValueError):
            pass
    return body.decode("latin-1")


class Words(HTMLParser):
    """The readable words of a page, one line per block."""
    SKIP = {"script", "style", "noscript", "template", "svg", "head"}
    BLOCKS = {"p", "div", "li", "br", "tr", "h1", "h2", "h3", "h4", "h5", "h6", "section", "article", "blockquote", "pre", "dt", "dd", "td", "th", "a"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out, self.hidden, self.title, self.in_title = [], 0, "", False

    def handle_starttag(self, tag, attrs):
        if tag == "title" and not self.title:
            self.in_title = True
        if tag in self.SKIP:
            self.hidden += 1
        elif tag == "body":
            self.hidden = 0  # A head that was never closed must not hide the page.
        elif tag in self.BLOCKS and tag != "a":
            self.out.append("\n")

    def handle_endtag(self, tag):
        if tag == "title":
            self.in_title = False
        if tag in self.SKIP:
            self.hidden = max(0, self.hidden - 1)
        elif tag in self.BLOCKS and tag != "a":
            self.out.append("\n")

    def handle_data(self, data):
        if self.in_title:
            self.title += data
        elif not self.hidden:
            self.out.append(data)


def words(html):
    """(title, text) of a page."""
    reader = Words()
    reader.feed(html)
    reader.close()
    lines = (re.sub(r"\s+", " ", line).strip() for line in "".join(reader.out).split("\n"))
    return re.sub(r"\s+", " ", reader.title).strip(), "\n".join(line for line in lines if line)


def short(text, size=400):
    text = re.sub(r"\s+", " ", str(text or "")).strip()
    return text if len(text) <= size else text[:size - 1].rstrip() + "…"
