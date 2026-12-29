"""Answers the app over stdin and stdout, one JSON object per line.

Every kind of work gets its own worker, so a slow download never holds up the
calendar, and opening a saved email never waits for Gmail.
"""
import json
import os
import queue
import sys
import threading
import traceback

from .account import Account, PigeonError


def backends():
    if os.environ.get("PIGEON_DEMO"):
        from .demo import DemoCalendar, DemoMail
        return DemoMail.same, DemoCalendar
    from .cal import Calendar
    from .mail import Mail
    return Mail, Calendar


def helpers(make_mail):
    if os.environ.get("PIGEON_DEMO"):
        from .demo import DemoFinder, DemoSorter
        return DemoSorter, DemoFinder
    from .finder import Finder
    from .sorter import Sorter
    return lambda: Sorter(make_mail()), lambda: Finder(make_mail())


def make_drive():
    if os.environ.get("PIGEON_DEMO"):
        from .demo import DemoDrive
        return DemoDrive()
    from .drive import Drive
    return Drive()


def make_life():
    if os.environ.get("PIGEON_DEMO"):
        from .demo import DemoLife
        return DemoLife()
    from .life import Life
    return Life()


MAIL = {"folders", "list", "mark", "move", "save_draft", "discard_draft", "contacts"}
# These never touch the network, so they answer at once whatever Gmail is doing.
NEAR = {"cached_list", "saved_folders", "saved_thread", "view", "preview", "save_attachment"}
CALENDAR = {"calendars", "events", "add", "update", "delete", "restore"}
LIFE = {"list", "show", "search", "soon", "add", "fix", "set", "forget", "undo"}
CONNECTIONS = {"list", "status", "test", "setup", "disconnect", "switch", "allow", "add", "drop"}


def serve():
    make_mail, make_calendar = backends()
    write_lock = threading.Lock()
    # Anything printed by mistake must not corrupt the replies.
    replies = os.fdopen(os.dup(1), "w", encoding="utf-8")
    sys.stdout = sys.stderr

    def answer(number, **reply):
        with write_lock:
            replies.write(json.dumps({"id": number, **reply}) + "\n")
            replies.flush()

    def tell(what, data):
        """News that nobody asked for just now, such as a call coming in."""
        with write_lock:
            try:
                replies.write(json.dumps({"event": what, "data": data}) + "\n")
                replies.flush()
            except (OSError, ValueError):
                pass  # The window is gone.

    def worker(jobs, target, allowed):
        while True:
            request = jobs.get()
            if request is None:
                return
            number, name = request.get("id"), str(request.get("do", "")).split(".")[-1]
            try:
                if name not in allowed:
                    raise PigeonError("Pigeon doesn't know how to do that.")
                answer(number, ok=True, result=getattr(target, name)(**request.get("with", {})))
            except PigeonError as error:
                answer(number, ok=False, error=str(error), kind=error.kind)
            except Exception as error:
                traceback.print_exc()
                answer(number, ok=False, error=f"Something broke in Pigeon ({type(error).__name__}: {error}).")

    make_sorter, make_finder = helpers(make_mail)
    from .connectors import make_connections
    from .everywhere import Everywhere  # Here, because it needs this file first.
    from .later import Later
    from .todo import Todo
    from .writing import Writing
    links = make_connections()
    from .calls import Calls
    calls = Calls(lambda state: tell("calls", state))
    # Sending has its own connection, so it can't disturb the reader.
    lanes = {"me": (Account(), {"state", "sign_in", "sign_out", "use_ai", "find_google", "use_google"}), "mail": (make_mail(), MAIL), "read": (make_mail(), {"thread"}), "ahead": (make_mail(), {"ahead"}), "near": (make_mail(), NEAR),
             "later": (Later(), {"list", "back", "snooze", "remind", "clear", "keep", "told"}),
             "writing": (Writing(), {"keep", "forget", "left"}),
             "cal": (make_calendar(), CALENDAR), "out": (make_mail(), {"send"}),
             "sort": (make_sorter(), {"step", "tags", "choose", "new_tag", "show", "again"}), "find": (make_finder(), {"ask"}),
             "drive": (make_drive(), {"list", "share", "unshare", "trash", "restore", "measure", "progress", "cancel"}), "up": (make_drive(), {"upload"}),
             "life": (make_life(), LIFE),
             # Two for the search box, so a slow Gmail never holds up what's on this computer.
             "look": (Everywhere(make_mail, make_calendar, links), {"near"}), "lookfar": (Everywhere(make_mail, make_calendar, links), {"far"}),
             "todo": (Todo(), {"everything", "understand", "read_event", "add", "edit", "tick", "remove", "clear", "move", "rename", "undo"}),
             # Hanging up has a lane of its own, so nothing can be in front of it.
             "calls": (calls, {"start", "contacts", "save_contact", "remove_contact", "history", "clear_history", "save", "drop"}),
             "dial": (calls, {"dial", "claude", "claude_answer", "connect"}),
             "call": (calls, {"answer", "mute", "move", "turn", "keys"}), "hang": (calls, {"hangup", "decline"}),
             "link": (links, CONNECTIONS), "watch": (links, {"news"}),
             "feeds": (links, {"posts", "saved_posts", "seen_posts"}),
             "pick": (links, {"popular", "follow", "unfollow"}), "peek": (links, {"peek"})}
    queues, threads = {}, []
    for lane, (target, allowed) in lanes.items():
        queues[lane] = queue.Queue()
        threads.append(threading.Thread(target=worker, args=(queues[lane], target, allowed)))
        threads[-1].start()
    for line in sys.stdin:
        try:
            request = json.loads(line)
        except ValueError:
            continue
        lane = str(request.get("do", "")).split(".")[0]
        if lane in queues:
            queues[lane].put(request)
        else:
            answer(request.get("id"), ok=False, error="Pigeon doesn't know how to do that.")
    # The window closed. Finish what was asked, such as saving a draft.
    calls.close()
    for jobs in queues.values():
        jobs.put(None)
    for thread in threads:
        thread.join()
