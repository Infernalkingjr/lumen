"""Watches for emailed login codes and offers each one with a Copy button.

Runs in the background, so it works with the window closed. Gmail tells it
when something arrives, so nothing is polled. Codes are never written down.
"""
import email
import email.policy
import html
import re
import subprocess
import sys
import threading
import time

from . import render
from .account import PigeonError
from .mail import Mail, people

WORD = re.compile(r"\b(?:code|passcode|otp|pin)\b|one[- ]time|인증 ?(?:번호|코드)|보안 ?코드|확인 ?코드|로그인 ?코드", re.I)
ABOUT = re.compile(r"single[- ]use|verif|security|log[- ]?in|sign[- ]?in|sign[- ]?up|access|authenti|one[- ]time|confirm|2fa|two[- ]factor|passcode|\botp\b|인증|보안|로그인|확인", re.I)
SALE = re.compile(r"(?:promo|discount|coupon|referral|voucher|gift|invite|zip|postal|qr|source|error)[\w -]{0,12}$", re.I)
CODE = re.compile(r"(?<![\w.,/#$€£₩@+-])(\d{3}[ -]\d{3}|\d{4,8}|[A-Z0-9]{4}-[A-Z0-9]{4}|(?=[A-Z]*\d)(?=\d*[A-Z])[A-Z0-9]{5,8})(?![\w%@/]|[.,:-]\d)")


def find_code(subject, text):
    """The login code in an email, or an empty string."""
    text = re.sub(r"https?://\S+", " ", text)[:6000]
    if not ABOUT.search(subject + "\n" + text):
        return ""
    best = None
    for place, words in enumerate((subject, text)):
        for near in WORD.finditer(words):
            if SALE.search(words[max(0, near.start() - 25):near.start()]):
                continue
            for m in CODE.finditer(words, max(0, near.start() - 60), near.end() + 160):
                if re.fullmatch(r"(?:19|20)\d\d", m[1]):
                    continue
                after = m.start() >= near.end()
                gap = m.start() - near.end() if after else near.start() - m.end() + 40
                if gap >= 0 and (best is None or (place, gap) < best[0]):
                    best = ((place, gap), m[1])
    if not best:
        return ""
    return re.sub(r"[ -]", "", best[1]) if re.fullmatch(r"\d{3}[ -]\d{3}", best[1]) else best[1]


def offer(code, sender):
    """Show the notification; its button copies the code."""
    who = re.sub(r"[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]", "", sender)[:60]
    try:
        done = subprocess.run(["notify-send", "-a", "Pigeon", "-i", "pigeon", "-t", "8000", "-A", "copy=Copy code", "--",
                               code, "Code from " + html.escape(who)], capture_output=True, text=True, timeout=900)
    except subprocess.TimeoutExpired:
        return  # Too old to be useful.
    if done.stdout.strip() == "copy":
        subprocess.run(["wl-copy", "--sensitive", "--", code], timeout=10)


class Watcher(Mail):
    def __init__(self):
        super().__init__()
        self.last = 0

    def look(self):
        count = self._select("INBOX")
        if not count:
            return
        if not self.last:
            self.last = int(self._uid("SEARCH", None, "ALL")[0].split()[-1])
            return
        fresh = [u for u in map(int, self._uid("SEARCH", None, f"UID {self.last + 1}:*")[0].split()) if u > self.last]
        for uid in fresh[-10:]:
            for _, raw in self._records(self._uid("FETCH", str(uid), "(UID BODY.PEEK[]<0.300000>)")):
                message = email.message_from_bytes(raw, policy=email.policy.default)
                plain, page = render.bodies(message)
                code = find_code(str(message.get("Subject", "")), plain if plain.strip() else render.to_text(page))
                if code:
                    sender = (people(message.get("From")) or [{"name": "an email"}])[0]["name"]
                    threading.Thread(target=offer, args=(code, sender), daemon=True).start()
        if fresh:
            self.last = fresh[-1]

    def watch(self):
        while True:
            try:
                if self._imap is None:
                    self._connect()
                self.look()
                with self._imap.idle(duration=600) as waiting:
                    for kind, _ in waiting:
                        if kind == "EXISTS":
                            break
            except Exception as error:  # Wi-Fi off, laptop asleep, keyring still locked.
                print(f"{type(error).__name__}: {error}" if not isinstance(error, PigeonError) else error, file=sys.stderr, flush=True)
                self._imap = None
                time.sleep(20)
