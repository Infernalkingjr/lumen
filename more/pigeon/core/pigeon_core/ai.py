"""Small questions for the AI that's already on this computer: Claude Code or OpenCode.

Email is written by strangers, so the AI gets no tools and can only answer in
a fixed shape. The worst a sneaky subject line can do is earn a wrong tag.
It's off until the user turns it on, because it sees who writes and about what.
"""
import json
import os
import re
import shutil
import signal
import sqlite3
import subprocess
from pathlib import Path

from .account import CACHE, PigeonError, cache_dir, write_private

NAMES = {"claude": "Claude Code", "opencode": "OpenCode"}
OFF = "AI is off. Turn it on in Pigeon's settings."


def config():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")


def program(which):
    """Where it is, or an empty string. The launcher starts apps with a short PATH, so the usual places are tried too."""
    home, tools = Path.home(), Path.home() / ".local/share/mise"
    places = {"claude": (os.environ.get("PIGEON_CLAUDE"), tools / "installs/claude/latest/claude", shutil.which("claude"), home / ".local/bin/claude"),
              "opencode": (os.environ.get("PIGEON_OPENCODE"), shutil.which("opencode"), home / ".opencode/bin/opencode", tools / "shims/opencode",
                           home / ".local/bin/opencode")}[which]
    return next((str(p) for p in places if p and os.access(p, os.X_OK)), "")


def opencode_settings():
    """The user's own OpenCode settings, for which company and model to use. They may have comments in them."""
    found = {}
    for name in ("opencode.json", "opencode.jsonc"):
        try:
            text = (config() / "opencode" / name).read_text()
            text = re.sub(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/', lambda m: m[1] or "", text)
            more = json.loads(re.sub(r",(\s*[}\]])", r"\1", text))
            found.update(more if isinstance(more, dict) else {})
        except (OSError, ValueError):
            pass
    return found


def used_before():
    """Whether AI sorted mail here before there was a switch for it. Then it stays on."""
    from .sorter import DATA
    try:
        db = sqlite3.connect(f"file:{DATA / 'tags.sqlite'}?mode=ro", uri=True, timeout=5)
        try:
            return db.execute("SELECT 1 FROM senders WHERE by='ai' LIMIT 1").fetchone() is not None
        finally:
            db.close()
    except sqlite3.Error:
        return False


def chosen():
    """(on, which)"""
    try:
        kept = json.loads((config() / "pigeon/ai.json").read_text())
        return kept.get("on") is True, str(kept.get("use") or "")
    except (OSError, ValueError, AttributeError):
        return used_before(), "claude"


def state():
    if os.environ.get("PIGEON_DEMO"):
        return {"asked": True, "on": True, "use": "claude", "list": [{"id": "claude", "name": "Claude Code", "model": "Haiku"}]}
    on, use = chosen()
    here = [i for i in NAMES if program(i)]
    model = str(opencode_settings().get("model") or "")
    rows = [{"id": i, "name": NAMES[i], "model": "Haiku" if i == "claude" else model} for i in here]
    # asked: whether the user has said yes or no yet.
    asked = (config() / "pigeon/ai.json").exists() or on
    return {"asked": asked, "on": on and bool(here), "use": use if use in here else here[0] if here else "", "list": rows}


def choose(on, which=""):
    if os.environ.get("PIGEON_DEMO"):
        return
    now = state()
    if which and which not in [r["id"] for r in now["list"]]:
        raise PigeonError("That AI isn't installed here.")
    if on and not now["list"]:
        raise PigeonError("AI needs Claude Code or OpenCode, and neither is installed here.")
    path = config() / "pigeon/ai.json"
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    write_private(path, json.dumps({"on": bool(on), "use": which or now["use"]}).encode())


def ready():
    return state()["on"]


def fits(value, schema):
    """Whether an answer has the shape that was asked for. Only the parts of JSON Schema that Pigeon uses."""
    kind = schema.get("type")
    if kind == "object":
        parts = schema.get("properties", {})
        return isinstance(value, dict) and all(k in value for k in schema.get("required", [])) and all(k in parts and fits(v, parts[k]) for k, v in value.items())
    if kind == "array":
        return isinstance(value, list) and all(fits(v, schema["items"]) for v in value)
    if kind == "integer":
        return isinstance(value, int) and not isinstance(value, bool)
    return isinstance(value, str) and ("enum" not in schema or value in schema["enum"])


def run(command, question, timeout, more=None):
    env = {k: v for k, v in os.environ.items() if not k.startswith(("CLAUDECODE", "CLAUDE_CODE_", "PYTHON"))}
    # An empty folder, so no project notes get mixed in. A group of its own, so nothing it started is left behind.
    job = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                           cwd=cache_dir("empty"), env={**env, **(more or {})}, start_new_session=True)
    try:
        return job.communicate(question, timeout=timeout)[0]
    except subprocess.TimeoutExpired:
        raise PigeonError("AI took too long. Try again in a moment.") from None
    finally:
        if job.poll() is None:
            try:
                os.killpg(job.pid, signal.SIGKILL)
            except OSError:
                pass
            job.communicate()


def ask_claude(role, question, schema, timeout):
    out = run([program("claude"), "-p", "--model", "haiku", "--tools", "", "--setting-sources", "", "--strict-mcp-config",
               "--no-session-persistence", "--system-prompt", role, "--json-schema", json.dumps(schema), "--output-format", "json"], question, timeout)
    try:
        reply = json.loads(out)
    except ValueError:
        raise PigeonError("AI isn't answering. Open Claude Code once to check it's signed in.") from None
    if reply.get("is_error") or not isinstance(reply.get("structured_output"), dict):
        if "limit" in str(reply.get("result", "")).lower():
            raise PigeonError("Claude's usage limit is used up for now, so AI is paused.")
        raise PigeonError("AI couldn't answer that. Try again.")
    return reply["structured_output"]


def ask_opencode(role, question, schema, timeout):
    """OpenCode with settings of Pigeon's own: every tool is refused, and only the company and model are the user's."""
    mine = opencode_settings()
    refuse = [{"action": "*", "resource": "*", "effect": "deny"}]
    system = (role + "\n\nAnswer with one JSON object and nothing else: no explanation, no code fence. It has to fit this JSON Schema:\n" + json.dumps(schema))
    settings = {k: mine[k] for k in ("model", "providers", "provider") if k in mine}
    settings.update({"$schema": "https://opencode.ai/config.json", "update": "disable", "snapshots": False, "permissions": refuse, "default_agent": "pigeon",
                     "agents": {"pigeon": {"mode": "primary", "system": system, "permissions": refuse}}})
    folder = cache_dir("opencode")
    (folder / "opencode").mkdir(exist_ok=True, mode=0o700)
    write_private(folder / "opencode/opencode.json", json.dumps(settings).encode())
    # Its sessions stay in Pigeon's own cache, away from the user's list. The sign-in is still theirs.
    out = run([program("opencode"), "run", "--standalone", "--format", "json", "--agent", "pigeon"], question, timeout, {"XDG_CONFIG_HOME": str(folder)})
    text, problem = "", ""
    for line in out.splitlines():
        try:
            row = json.loads(line)
        except ValueError:
            continue
        if row.get("type") == "text":
            text = str((row.get("part") or {}).get("text") or "")
        elif row.get("type") == "error":
            problem = json.dumps(row.get("error"))
    if not text:
        if re.search(r"limit|quota|credit", problem, re.I):
            raise PigeonError("OpenCode's usage limit is used up for now, so AI is paused.")
        raise PigeonError("AI isn't answering. Open OpenCode once to check it's signed in.")
    first, last = text.find("{"), text.rfind("}")
    try:
        answer = json.loads(text[first:last + 1])
    except ValueError:
        answer = None
    if not fits(answer, schema):
        raise PigeonError("AI couldn't answer that. Try again.")
    return answer


def ask(role, question, schema, timeout=60):
    now = state()
    if not now["on"]:
        raise PigeonError(OFF)
    try:
        return {"claude": ask_claude, "opencode": ask_opencode}[now["use"]](role, question, schema, timeout)
    except OSError:
        raise PigeonError("AI didn't start. Try again.") from None
