"""A made-up phone that answers like the `calls` command. For tests and the demo.

It only reads and writes one JSON file in the folder PIGEON_FAKE_CALLS names.
Nothing here can reach Bluetooth or a phone. `fake ...` plays the other side.
The format is the one in the calls docs (~/Projects/phone-calls).
"""
import fcntl
import json
import os
import re
import sys
import time
from pathlib import Path

PEOPLE = [("Mina Park", "+1 555 010 0134"), ("Sam Reed", "+1 555 010 0177"), ("Sam Reed", "+1 555 010 0178"), ("Dr. Hale's office", "+1 555 010 0150"), ("Pizza Corner", "+1 555 010 0166")]
CODES = {"failed": 1, "usage": 2, "no": 3, "busy": 4, "refused": 5, "offline": 6, "who": 7, "gone": 8}


def start():
    now = int(time.time())
    past = lambda name, number, way, ago, seconds, result, who="you": {"id": f"h{ago}", "when": now - ago, "name": name, "number": number, "hidden": not number, "direction": way, "who": who, "seconds": seconds, "result": result}
    return {"phone": {"connected": True, "connecting": False, "name": "Demo phone", "problem": ""}, "calls": [], "muted": False, "talking": "", "audio": "", "asking": None, "claude": None, "last": None,
            "next": 6, "log": [], "saved": [],
            "contacts": [{"id": f"c{i}", "name": n, "number": p, "source": "calls"} for i, (n, p) in enumerate(PEOPLE, 1)] + [{"id": "life1", "name": "Aunt June", "number": "+1 555 010 0120", "source": "life"}],
            "history": [past("Mina Park", "+15550100134", "in", 5400, 312, "answered"), past("", "+15550100199", "in", 90000, 0, "missed"), past("Pizza Corner", "+15550100166", "out", 180000, 74, "answered", "claude")]}


def bare(number):
    return re.sub(r"[\s().-]", "", number)


def public(state):
    return {k: state[k] for k in ("phone", "calls", "muted", "talking", "audio", "asking", "claude", "last")}


def fail(code, text):
    print(json.dumps({"error": text, "code": code}))
    sys.exit(CODES[code])


def main(argv):
    home = Path(os.environ["PIGEON_FAKE_CALLS"])
    home.mkdir(parents=True, exist_ok=True)
    path = home / "state.json"

    def read():
        try:
            return json.loads(path.read_text())
        except OSError:
            return start()
    words = [a for a in argv if a != "--json"]
    if words[:1] == ["watch"]:
        last, parent = None, os.getppid()
        while os.getppid() == parent:
            now = json.dumps(public(read()))
            if now != last:
                print(now, flush=True)
                last = now
            time.sleep(.03)
        return
    with open(home / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = read()
        if words[0] not in ("status", "contacts", "history", "fake"):
            state["log"].append(words)
        answer = act(state, words)
        part = path.with_suffix(".part")
        part.write_text(json.dumps(state))
        part.replace(path)
    print(json.dumps(answer))


def act(state, words):
    what, rest, calls = words[0], words[1:], state["calls"]
    done = {"ok": True}

    def option(name, other=None):
        return rest[rest.index(name) + 1] if name in rest else other

    def named(number):
        return next((c["name"] for c in state["contacts"] if bare(c["number"]) == number), "")

    def the(id=None, waiting=False):
        found = next((c for c in calls if c["id"] == id), None) if id else calls[0] if calls else None
        return found or fail("gone", "That call is over.")

    def new(number, way, kind, who="you"):
        state["next"] += 1
        calls.append({"id": f"k{state['next']}", "state": kind, "direction": way, "name": named(number), "number": number, "hidden": not number, "since": time.time(), "answered": None, "who": who})
        return calls[-1]

    def begin(who, about=""):
        number = bare(rest[0])
        if not state["phone"]["connected"]:
            fail("offline", "The phone isn't connected.")
        if calls:
            fail("busy", "There's already a call.")
        if not re.fullmatch(r"\+?\d{5,15}", number):
            fail("refused", "Use the phone itself for that one.")
        call = new(number, "out", "dialing", who)
        state.update(talking=who, audio="laptop", muted=False, claude=words_of(call, about) if who == "claude" else None)
        return {"started": True, "call": call["id"]}

    def words_of(call, about):
        return {"call": call["id"], "state": "starting", "about": about, "language": "en", "problem": "", "lines": [], "message": None, "saved": False}

    def pickup(call, who="you"):
        call.update(state="active", answered=time.time(), who=who)
        state.update(talking=who, audio="laptop", muted=False)

    def end(call, result=None):
        calls.remove(call)
        result = result or ("answered" if call["answered"] else "missed" if call["direction"] == "in" else "no answer")
        over = {k: call[k] for k in ("id", "name", "number", "hidden", "direction", "who")} | {"seconds": int(time.time() - call["answered"]) if call["answered"] else 0, "result": result}
        state["last"] = over
        state["history"].insert(0, over | {"when": call["since"]})
        if state["claude"] and state["claude"]["call"] == call["id"]:
            state["claude"]["state"] = "over"
        if not calls:
            state.update(talking="", audio="", muted=False)

    if what == "status":
        return public(state)
    if what == "connect":
        state["phone"].update(connected=True, problem="")
    elif what == "dial":
        return begin("you")
    elif what == "claude":
        return begin("claude", sys.stdin.read() if option("--about") == "-" else option("--about"))
    elif what == "claude-answer":
        call = the(option("--call"))
        pickup(call, "claude")
        state["claude"] = words_of(call, "")
        return {"started": True, "call": call["id"]}
    elif what == "answer":
        pickup(the(*rest[:1]))
    elif what == "decline":
        end(the(*rest[:1]), "declined")
    elif what == "hangup":
        end(the(*rest[:1]))
    elif what in ("mute", "keys", "to-phone", "to-laptop", "take-over", "give-back"):
        the()
        if what == "mute":
            state["muted"] = rest[0] == "on"
        elif what in ("to-phone", "to-laptop"):
            state["audio"] = what[3:]
        elif what != "keys":
            state["talking"] = "you" if what == "take-over" else "claude"
            state["claude"]["lines"].append({"n": len(state["claude"]["lines"]) + 1, "who": "note", "text": "You took over" if what == "take-over" else "Claude is back", "at": time.time()})
    elif what == "save":
        state["claude"]["saved"] = True
        state["saved"].append(state["claude"]["call"])
        return {"saved": "/made/up/call.md"}
    elif what == "close":
        state["claude"] = None
    elif what == "contacts":
        return state["contacts"]
    elif what == "contact":
        if rest[0] == "add":
            state["next"] += 1
            state["contacts"].append({"id": option("--id", f"c{state['next']}"), "name": rest[1], "number": rest[2], "source": "calls"})
            return state["contacts"][-1]
        there = next((c for c in state["contacts"] if c["id"] == rest[1]), None) or fail("who", "There's no such contact.")
        if there["source"] == "life":
            fail("failed", "That one comes from Life. Change it there.")
        if rest[0] == "remove":
            state["contacts"].remove(there)
        else:
            there.update(dict(a[2:].split("=", 1) for a in rest[2:]))
        return there
    elif what == "history":
        if rest == ["--clear"]:
            state["history"] = []
            return done
        return state["history"]
    elif what == "fake":  # The other side.
        if rest[0] == "ring":
            new(bare(rest[1]) if len(rest) > 1 else "", "in", "waiting" if calls else "incoming")
        elif rest[0] == "pickup":
            pickup(calls[0], calls[0]["who"])
        elif rest[0] == "hangup":
            end(calls[-1])
        elif rest[0] == "say":
            state["claude"]["lines"].append({"n": len(state["claude"]["lines"]) + 1, "who": rest[2] if len(rest) > 2 else "them", "text": rest[1], "at": time.time()})
        elif rest[0] == "message":
            state["claude"]["message"] = {"who": rest[1], "when": time.time(), "text": rest[2]}
        elif rest[0] == "asking":
            state["asking"] = {"what": "dial", "name": "", "number": "+15550100134", "who": "you", "about": "", "until": time.time() + 60} if rest[1] == "on" else None
        elif rest[0] == "phone":
            state["phone"].update(connected=rest[1] == "on")
        elif rest[0] == "log":
            return state["log"]
    else:
        fail("usage", "Unknown command.")
    return done


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (BrokenPipeError, KeyboardInterrupt):
        pass
