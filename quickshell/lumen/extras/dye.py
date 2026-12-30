#!/usr/bin/python3
"""Theme colours for other programs. For the extras "dyeapps", "prompt", "folders", "iconpacks" and "browsertheme".
dye.py on apps|folders           colour them, or colour them again
dye.py on prompt mine|line|two|blocks
dye.py off apps|prompt|folders|icons|all    everything as it was before
dye.py icons list | set PACK
dye.py browser                   makes a theme folder for Chromium browsers and prints where. The person installs it
Every file is copied before it's changed the first time, in ~/.local/share/lumen/dyed. If it was changed by somebody
else since then, only Lumen's own lines come out of it again. Prints JSON."""
import configparser, fcntl, hashlib, json, os, re, secrets, shutil, stat, struct, subprocess, sys, tomllib, zlib

HOME = os.path.expanduser("~")
CFG = os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config"
DATA = os.environ.get("XDG_DATA_HOME") or HOME + "/.local/share"
KEEP = DATA + "/lumen/dyed"
SANDBOX = bool(os.environ.get("LUMEN_SANDBOX"))
START, END = "Lumen's colours, start", "Lumen's colours, end"


def colours():
    with open(CFG + "/lumen/current-theme.json") as f:
        t = json.load(f)
    for k in ("bg", "surface", "surface2", "overlay", "text", "subtext", "muted", "accent", "accent2", "onAccent", "red", "green", "yellow", "blue", "magenta", "cyan"):
        if not re.fullmatch("#[0-9a-fA-F]{6}", str(t.get(k))):
            raise ValueError("the theme has no " + k)
    t["term"] = [c for c in t.get("term", []) if re.fullmatch("#[0-9a-fA-F]{6}", str(c))]
    if len(t["term"]) != 16:
        l = [t[k] for k in ("surface2", "red", "green", "yellow", "blue", "magenta", "cyan", "subtext")]
        t["term"] = l + [t["muted"]] + l[1:7] + [t["text"]]
    return t


def mix(a, b, f):
    a, b = ([int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * f):02x}" for x, y in zip(a, b))


# ---------- files, and how they come back ----------
def write(path, data, mode=0o644):
    """All of a file or nothing. Somebody's settings can hold secrets: until it has the right permissions nobody else can open it"""
    data = data.encode() if isinstance(data, str) else data
    new = f"{path}.lumen-{secrets.token_hex(6)}"
    fd = os.open(new, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600)
    try:
        with open(fd, "wb") as f: f.write(data); f.flush(); os.fchmod(fd, mode); os.fsync(fd)
        os.replace(new, path)
    except BaseException:
        try: os.unlink(new)
        except OSError: pass
        raise


def look(path):
    """What's in a file and its permissions, or (None, 0) if it isn't there"""
    try: fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
    except FileNotFoundError: return None, 0
    with open(fd, "rb") as f:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode): raise ValueError(f"{path} isn't a file")
        return f.read(), stat.S_IMODE(st.st_mode)


real = os.path.realpath         # behind a link (dotfiles) it's the file that's changed. The link stays


def private(d):
    os.makedirs(d, mode=0o700, exist_ok=True); os.chmod(d, 0o700)


class Kept:
    """What was there before, for one kind of thing"""
    def __init__(self, what):
        self.dir = f"{KEEP}/{what}"; self.file = self.dir + "/list.json"
        try:
            with open(self.file) as f: self.list = json.load(f)
        except (OSError, ValueError): self.list = {}

    def save(self): private(KEEP); private(self.dir); write(self.file, json.dumps(self.list, indent=1), 0o600)

    def read(self, path): return (look(path)[0] or b"").decode()

    def put(self, path, text):
        """Writes a file. The first time it's copied, and written down, before anything changes"""
        name, path = path, real(path); was, mode = look(path)
        if path not in self.list:
            private(KEEP); private(self.dir); e = {"kind": "none"}
            if was is not None:
                copy = self.dir + "/" + hashlib.sha256(path.encode()).hexdigest()[:16]
                write(copy, was, 0o600); e = {"kind": "file", "copy": copy, "mode": mode}
            made, d = [], os.path.dirname(path)
            while not os.path.isdir(d): made.append(d); d = os.path.dirname(d)
            self.list[path] = {**e, "name": name, "made": made, "wrote": ""}; self.save()
        self.list[path]["wrote"] = hashlib.sha256(text.encode()).hexdigest(); self.save()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        write(path, text, 0o644 if was is None else mode)

    def back(self, undo=None):
        """All of them as they were. `undo` takes our lines out of a file that somebody changed since"""
        notes = []
        for path, was in list(self.list.items()):
            try:
                data, mode = look(path)
                if data is None: pass      # they deleted it: it stays deleted
                elif hashlib.sha256(data).hexdigest() == was["wrote"]: self.restore(path, was)
                else:
                    now = data.decode(); text = undo(was["name"], now, was) if undo else None
                    if text is None: os.replace(path, path + ".changed"); self.restore(path, was); notes.append(f"{path} was changed since. That one is {path}.changed now")
                    elif text != now: write(path, text, mode)
                for d in was["made"]:
                    try: os.rmdir(d)
                    except OSError: break
            except (OSError, ValueError) as e:
                notes.append(f"{path}: {getattr(e, 'strerror', None) or e}"); continue
            del self.list[path]; self.save()
        if not self.list: shutil.rmtree(self.dir, ignore_errors=True)
        return notes

    def restore(self, path, was):
        if was["kind"] == "file": write(path, look(was["copy"])[0], was["mode"])
        elif os.path.lexists(path): os.unlink(path)


def without(text, mark="#"):
    # the line end in front was ours too, unless there's something behind it now
    return re.sub(rf"(\n?){re.escape(mark)} {re.escape(START)}\n.*?{re.escape(mark)} {re.escape(END)}\n", lambda m: m[1] if m.end() < len(text) and mark == "#" else "", text, flags=re.S)


def block(lines, mark="#"): return f"{mark} {START}\n{lines}\n{mark} {END}\n"


def signal(name, sig):
    if not SANDBOX: subprocess.run(["pkill", f"-{sig}", "-u", str(os.getuid()), "-x", name], stderr=subprocess.DEVNULL)


# ---------- programs ----------
def add(k, path, lines):
    """Our lines at the end of a file that's there already"""
    text = without(k.read(path))
    k.put(path, text + "\n" + block(lines))


def kitty(k, t):
    path = CFG + "/kitty/kitty.conf"
    if not os.path.exists(path): return None
    k.put(CFG + "/kitty/lumen-colours.conf", "\n".join([f"background {t['bg']}", f"foreground {t['text']}", f"cursor {t['accent']}", f"cursor_text_color {t['bg']}", f"selection_background {t['overlay']}", f"selection_foreground {t['text']}", f"url_color {t['accent']}",
        f"active_border_color {t['accent']}", f"inactive_border_color {t['overlay']}", f"active_tab_background {t['accent']}", f"active_tab_foreground {t['onAccent']}", f"inactive_tab_background {t['surface2']}", f"inactive_tab_foreground {t['subtext']}"] + [f"color{i} {c}" for i, c in enumerate(t["term"])]) + "\n")
    add(k, path, "include lumen-colours.conf"); signal("kitty", "USR1"); return True


def alacritty(k, t):
    path = CFG + "/alacritty/alacritty.toml"
    if not os.path.exists(path): return None
    n = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
    lines = f'[colors.primary]\nbackground = "{t["bg"]}"\nforeground = "{t["text"]}"\n[colors.cursor]\ncursor = "{t["accent"]}"\ntext = "{t["bg"]}"\n[colors.selection]\nbackground = "{t["overlay"]}"\ntext = "{t["text"]}"\n'
    lines += "\n".join(f"[colors.{w}]\n" + "\n".join(f'{x} = "{t["term"][i + o]}"' for i, x in enumerate(n)) for w, o in (("normal", 0), ("bright", 8)))
    try: tomllib.loads(without(k.read(path)) + "\n" + block(lines))
    except tomllib.TOMLDecodeError: return "has colours of its own"
    add(k, path, lines); return True


def ghostty(k, t):
    path = CFG + "/ghostty/config"
    if not os.path.exists(path): return None
    k.put(CFG + "/ghostty/lumen-colours", "\n".join([f"background = {t['bg']}", f"foreground = {t['text']}", f"cursor-color = {t['accent']}", f"selection-background = {t['overlay']}", f"selection-foreground = {t['text']}"] + [f"palette = {i}={c}" for i, c in enumerate(t["term"])]) + "\n")
    add(k, path, "config-file = lumen-colours"); signal("ghostty", "USR2"); return True


def btop(k, t):
    path = CFG + "/btop/btop.conf"
    if not os.path.exists(path): return None
    text = k.read(path); m = re.search(r'^color_theme *= *"([^"\n]*)"', text, re.M)
    if not m: return None
    c = {"main_bg": t["bg"], "main_fg": t["text"], "title": t["text"], "hi_fg": t["accent"], "selected_bg": t["surface2"], "selected_fg": t["accent"], "inactive_fg": t["muted"], "graph_text": t["subtext"], "meter_bg": t["surface2"], "proc_misc": t["accent2"], "div_line": t["overlay"]}
    c.update({b + "_box": t["overlay"] for b in ("cpu", "mem", "net", "proc")})
    for g, (a, b, e) in {"temp": ("green", "yellow", "red"), "cpu": ("accent", "accent", "red"), "free": ("green",) * 3, "cached": ("cyan",) * 3, "available": ("yellow",) * 3, "used": ("accent", "yellow", "red"), "download": ("accent",) * 3, "upload": ("accent2",) * 3, "process": ("accent", "yellow", "red")}.items():
        c.update({g + "_start": t[a], g + "_mid": t[b], g + "_end": t[e]})
    k.put(CFG + "/btop/themes/lumen-colours.theme", "".join(f'theme[{n}]="{v}"\n' for n, v in c.items()))
    if m[1] != "lumen-colours":
        k.put(path, text[:m.start(1)] + "lumen-colours" + text[m.end(1):]); k.list[real(path)]["theme"] = m[1]; k.save()
    signal("btop", "USR2"); return True


def nvim(k, t):
    if not any(os.path.exists(CFG + "/nvim/init." + e) for e in ("lua", "vim")): return None
    g = {"Normal": ("text", "bg"), "NormalFloat": ("text", "surface"), "FloatBorder": ("overlay", "surface"), "CursorLine": (None, "surface"), "CursorLineNr": ("accent", None, "bold"), "LineNr": ("muted", None), "Visual": (None, "overlay"), "Search": ("bg", "yellow"), "IncSearch": ("onAccent", "accent"), "CurSearch": ("onAccent", "accent"),
         "Pmenu": ("text", "surface"), "PmenuSel": ("onAccent", "accent"), "PmenuSbar": (None, "surface2"), "PmenuThumb": (None, "overlay"), "StatusLine": ("text", "surface2"), "StatusLineNC": ("muted", "surface"), "TabLine": ("subtext", "surface"), "TabLineSel": ("onAccent", "accent"), "TabLineFill": (None, "bg"), "WinSeparator": ("overlay", None), "ColorColumn": (None, "surface"),
         "SignColumn": (None, "bg"), "Folded": ("subtext", "surface"), "NonText": ("overlay", None), "MatchParen": ("accent", "surface2", "bold"), "Directory": ("accent", None), "Title": ("accent", None, "bold"), "ErrorMsg": ("red", None), "WarningMsg": ("yellow", None), "ModeMsg": ("subtext", None), "Question": ("green", None),
         "Comment": ("muted", None, "italic"), "String": ("green", None), "Character": ("green", None), "Number": ("yellow", None), "Boolean": ("yellow", None), "Constant": ("yellow", None), "Identifier": ("text", None), "Function": ("blue", None), "Statement": ("magenta", None), "Keyword": ("magenta", None), "Operator": ("subtext", None), "PreProc": ("cyan", None), "Type": ("cyan", None), "Special": ("accent2", None), "Delimiter": ("subtext", None), "Underlined": ("accent", None, "underline"), "Todo": ("bg", "yellow", "bold"), "Error": ("red", None),
         "DiagnosticError": ("red", None), "DiagnosticWarn": ("yellow", None), "DiagnosticInfo": ("blue", None), "DiagnosticHint": ("cyan", None), "DiagnosticOk": ("green", None), "Added": ("green", None), "Changed": ("yellow", None), "Removed": ("red", None), "@variable": ("text", None), "@property": ("text", None), "@tag": ("magenta", None), "@markup.heading": ("accent", None, "bold")}
    add_ = {"DiffAdd": "green", "DiffChange": "yellow", "DiffDelete": "red", "DiffText": "blue"}
    lines = [f'h("{n}", {{ ' + ", ".join([f'{w} = "{t[x]}"' for w, x in zip(("fg", "bg"), v) if x] + [f"{x} = true" for x in v[2:]]) + " })" for n, v in g.items()]
    lines += [f'h("{n}", {{ bg = "{mix(t["bg"], t[c], 0.2)}" }})' for n, c in add_.items()] + [f'vim.g.terminal_color_{i} = "{c}"' for i, c in enumerate(t["term"])]
    k.put(CFG + "/nvim/colors/lumen-colours.lua", "-- Made by Lumen from the theme you have on\nvim.cmd('highlight clear')\nvim.o.termguicolors = true\n" + f"vim.o.background = '{'dark' if t.get('dark', True) else 'light'}'\nvim.g.colors_name = 'lumen-colours'\nlocal function h(n, o) vim.api.nvim_set_hl(0, n, o) end\n" + "\n".join(lines) + "\n")
    # after everything else, and again when the theme changed while it was open
    k.put(CFG + "/nvim/after/plugin/lumen-colours.lua", """-- Made by Lumen. Gone again when "Your theme in more programs" is switched off
local file, last = vim.fn.stdpath("config") .. "/colors/lumen-colours.lua", nil
local function wear()
  local s = vim.uv.fs_stat(file)
  if s and (last ~= s.mtime.sec .. "." .. s.mtime.nsec or vim.g.colors_name ~= "lumen-colours") then
    last = s.mtime.sec .. "." .. s.mtime.nsec
    pcall(vim.cmd.colorscheme, "lumen-colours")
  end
end
wear()
vim.api.nvim_create_autocmd({ "VimEnter", "FocusGained" }, { callback = function() vim.schedule(wear) end })
""")
    return True


def tmux(k, t):
    path = next((p for p in (CFG + "/tmux/tmux.conf", HOME + "/.tmux.conf") if os.path.exists(p)), None)
    if not path: return None
    add(k, path, "\n".join([f'set -g status-style "bg={t["surface"]},fg={t["subtext"]}"', f'set -g window-status-current-style "bg={t["accent"]},fg={t["onAccent"]},bold"', f'set -g window-status-style "fg={t["subtext"]}"', f'set -g pane-border-style "fg={t["overlay"]}"', f'set -g pane-active-border-style "fg={t["accent"]}"',
                            f'set -g message-style "bg={t["accent"]},fg={t["onAccent"]}"', f'set -g mode-style "bg={t["overlay"]},fg={t["text"]}"']))
    if not SANDBOX and shutil.which("tmux"): subprocess.run(["tmux", "source-file", path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
    return True


def codes(k, t):
    did = None
    for d in ("Code", "VSCodium", "Code - OSS", "Cursor"):
        path = f"{CFG}/{d}/User/settings.json"
        if not os.path.exists(path): continue
        text = without(k.read(path), "//")
        if "workbench.colorCustomizations" in text or "{" not in text: did = did or "has colours of its own"; continue
        c = {"editor.background": "bg", "editor.foreground": "text", "editorLineNumber.foreground": "muted", "editorLineNumber.activeForeground": "accent", "editorCursor.foreground": "accent", "editor.selectionBackground": "overlay", "editor.lineHighlightBackground": "surface", "editorWidget.background": "surface", "editorGroupHeader.tabsBackground": "surface",
             "sideBar.background": "surface", "sideBar.foreground": "subtext", "sideBarSectionHeader.background": "surface", "activityBar.background": "surface", "activityBar.foreground": "accent", "activityBarBadge.background": "accent", "activityBarBadge.foreground": "onAccent", "statusBar.background": "surface", "statusBar.foreground": "subtext",
             "titleBar.activeBackground": "surface", "titleBar.activeForeground": "text", "titleBar.inactiveBackground": "surface", "tab.activeBackground": "bg", "tab.activeForeground": "text", "tab.inactiveBackground": "surface", "tab.inactiveForeground": "muted", "tab.activeBorderTop": "accent", "panel.background": "bg", "panel.border": "overlay", "input.background": "surface2", "input.foreground": "text",
             "button.background": "accent", "button.foreground": "onAccent", "focusBorder": "accent", "list.activeSelectionBackground": "overlay", "list.activeSelectionForeground": "text", "list.hoverBackground": "surface2", "terminal.background": "bg", "terminal.foreground": "text", "progressBar.background": "accent", "badge.background": "accent", "badge.foreground": "onAccent"}
        names = ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"]
        o = {n: t[v] for n, v in c.items()} | {f"terminal.ansi{'Bright' * (i > 7)}{names[i % 8]}": x for i, x in enumerate(t["term"])}
        at = re.match(r"(?:\s|//[^\n]*\n|/\*.*?\*/)*\{", text, re.S)
        if not at: did = did or "can't be read"; continue
        rest = text[at.end():]
        k.put(path, text[:at.end()] + "\n" + block('"workbench.colorCustomizations": ' + json.dumps(o) + ",", "//") + rest); did = True
    return did


APPS = {"kitty": kitty, "Alacritty": alacritty, "Ghostty": ghostty, "btop": btop, "Neovim": nvim, "tmux": tmux, "VS Code": codes}


def apps_undo(path, now, was):
    if path.endswith("/btop.conf"): return re.sub(r'^(color_theme *= *)"lumen-colours"', lambda m: f'{m[1]}"{was.get("theme", "Default")}"', now, flags=re.M)
    if was["kind"] == "none": return None
    return without(now, "//" if path.endswith(".json") else "#")


def apps(k, t):
    did, left = [], {}
    for name, f in APPS.items():
        try: r = f(k, t)
        except (OSError, ValueError, subprocess.SubprocessError) as e: r = str(e)
        if r is True: did.append(name)
        elif r: left[name] = r
    return {"did": did, "left": left}


# ---------- the prompt ----------
def prompt(k, t, look):
    path = real(os.environ.get("STARSHIP_CONFIG") or CFG + "/starship.toml")
    if look not in ("mine", "line", "two", "blocks"): raise ValueError("no such look")
    pal = f'[palettes.lumen]\n' + "\n".join(f'{n} = "{t[c]}"' for n, c in {"black": "bg", "red": "red", "green": "green", "yellow": "yellow", "blue": "blue", "purple": "magenta", "cyan": "cyan", "white": "text", "accent": "accent", "accent2": "accent2", "ink": "onAccent", "card": "surface2", "text": "text", "soft": "subtext", "faint": "muted"}.items())
    if look == "mine":
        if path in k.list and k.list[path].get("look") != "mine": k.back()        # from one of ours back to theirs first
        text = without(k.read(path))
        new = block('palette = "lumen"') + text + "\n" + block(pal)
        try: tomllib.loads(new)
        except tomllib.TOMLDecodeError: return {"left": {"starship": "Your starship.toml has a palette already, or a mistake in it"}, "did": []}
    else:
        if k.list.get(path, {}).get("look") == "mine": k.back(prompt_undo)
        gone = '[username]\nshow_always = false\n' if look != "blocks" else ""
        head = '"$schema" = "https://starship.rs/config-schema.json"\n# Made by Lumen. Yours comes back when "Prompt" is switched off\nadd_newline = true\npalette = "lumen"\n'
        if look == "line": body = '''format = "$directory$git_branch$git_status$cmd_duration$character"
[directory]
format = "[$path](bold accent)[$read_only](red) "
truncation_length = 2
[git_branch]
format = "[$branch](soft) "
[git_status]
format = "([$ahead_behind$modified$untracked](yellow) )"
modified = "*"
untracked = "+"
ahead = "↑$count"
behind = "↓$count"
diverged = "↑$ahead_count↓$behind_count"
[cmd_duration]
min_time = 3000
format = "[$duration](faint) "
[character]
success_symbol = "[›](bold accent)"
error_symbol = "[›](bold red)"
'''
        elif look == "two": body = '''format = """
[┌─ ](faint)$directory$git_branch$git_status$fill$cmd_duration$time
[└─](faint)$character"""
[fill]
symbol = "─"
style = "card"
[directory]
format = "[$path](bold text)[$read_only](red) "
truncation_length = 4
[git_branch]
format = "[on](faint) [$branch](accent) "
[git_status]
format = "([$ahead_behind$staged$modified$untracked](yellow) )"
staged = "●"
modified = "○"
untracked = "+"
ahead = "↑$count"
behind = "↓$count"
diverged = "↑$ahead_count↓$behind_count"
[cmd_duration]
min_time = 2000
format = " [$duration](soft)"
[time]
disabled = false
time_format = "%H:%M"
format = " [$time](faint)"
[character]
success_symbol = "[ ](accent)"
error_symbol = "[ ✗](red)"
'''
        else: body = '''format = "[\\uE0B6](accent)$username$directory[\\uE0B4](fg:accent bg:card)$git_branch$git_status[\\uE0B4](fg:card) $character"
right_format = "$cmd_duration"
[username]
show_always = false
format = "[$user ](fg:ink bg:accent)"
[directory]
format = "[$path ](bold fg:ink bg:accent)"
truncation_length = 2
[git_branch]
format = "[ $branch ](fg:text bg:card)"
[git_status]
format = "([$ahead_behind$modified$untracked ](fg:yellow bg:card))"
modified = "*"
untracked = "+"
ahead = "↑$count"
behind = "↓$count"
diverged = "↑$ahead_count↓$behind_count"
[cmd_duration]
min_time = 2000
format = "[$duration](faint)"
[character]
success_symbol = "[❯](accent)"
error_symbol = "[❯](red)"
'''
        new = head + body + gone + pal + "\n"; tomllib.loads(new)
    k.put(path, new); k.list[path]["look"] = look; k.save()
    return {"did": ["starship"], "left": {}}


def prompt_undo(path, now, was):
    return without(now) if was.get("look") == "mine" and was["kind"] != "none" else None


# ---------- icons ----------
def gset(*a):
    env = dict(os.environ); env.update({"GSETTINGS_BACKEND": "keyfile"} if SANDBOX else {})
    try: r = subprocess.run(["gsettings", *a], env=env, capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.SubprocessError): return ""
    return r.stdout.strip().strip("'")


KEY = ("org.gnome.desktop.interface", "icon-theme")
PLACES = [HOME + "/.icons", DATA + "/icons", "/usr/local/share/icons", "/usr/share/icons"]
OURS = "Lumen-folders-"


def pack_dir(name):
    return next((f"{p}/{name}" for p in PLACES if "/" not in name and name not in ("", ".", "..") and os.path.isfile(f"{p}/{name}/index.theme")), None)


def index(name):
    d = pack_dir(name); c = configparser.RawConfigParser(strict=False, interpolation=None); c.optionxform = str
    if d:
        try: c.read(d + "/index.theme", encoding="utf-8")
        except (configparser.Error, UnicodeDecodeError, OSError): pass
    return d, c


def before(value=None):
    """The pack from before Lumen touched it"""
    f = KEEP + "/icon-theme"
    if value is None:
        try: return open(f).read()
        except OSError: return None
    private(KEEP); write(f, value, 0o600)


def folders(t):
    src = "/usr/share/icons/Papirus"
    if not os.path.isdir(src): return {"did": [], "left": {"folders": "The Papirus icons aren't installed"}}
    now = gset("get", *KEY)
    if not now.startswith(OURS): before(now)
    base = before() or "Papirus"
    if base.startswith("Papirus"): base = "Papirus-Dark" if t.get("dark", True) else "Papirus-Light"
    a = t["accent"]; name = f"{OURS}{hashlib.sha256((a + base).encode()).hexdigest()[:8]}"; to = f"{DATA}/icons/{name}"
    if not os.path.exists(to + "/index.theme"):
        shutil.rmtree(to, ignore_errors=True)
        dirs = []
        swap = {"#5294e2": a, "#4877b1": mix(a, "#000000", 0.24), "#1d344f": mix(a, "#000000", 0.66)}
        for size in (16, 22, 24, 32, 48, 64):
            d = f"{size}x{size}/places"; here = f"{src}/{d}"
            if not os.path.isdir(here): continue
            os.makedirs(f"{to}/{d}"); dirs.append((d, size))
            for f in os.listdir(here):
                m = re.fullmatch(r"(folder|user)(-blue)?(-[a-z-]+)?\.svg", f)
                real = os.path.basename(os.path.realpath(f"{here}/{f}"))
                if not m or not re.match(r"(folder|user)-blue(-|\.)", real): continue
                with open(f"{here}/{real}", encoding="utf-8") as s: svg = s.read()
                with open(f"{to}/{d}/{f}", "w", encoding="utf-8") as o: o.write(re.sub("#[0-9a-fA-F]{6}", lambda m: swap.get(m[0].lower(), m[0]), svg))
            for link in ("inode-directory",):
                if os.path.exists(f"{to}/{d}/folder.svg"): shutil.copy(f"{to}/{d}/folder.svg", f"{to}/{d}/{link}.svg")
        text = f"[Icon Theme]\nName=Lumen folders\nComment=Folders in the theme's colour. Made by Lumen\nInherits={base},hicolor\nDirectories={','.join(d for d, _ in dirs)}\n\n"
        text += "\n".join(f"[{d}]\nContext=Places\nSize={s}\n" + (f"Type=Scalable\nMinSize=64\nMaxSize=512\n" if s == 64 else "Type=Fixed\n") for d, s in dirs)
        with open(to + "/index.theme", "w") as o: o.write(text)
    gset("set", *KEY, name); drop(name)
    return {"did": ["folders"], "left": {}}


def drop(but=""):
    root = DATA + "/icons"
    for n in os.listdir(root) if os.path.isdir(root) else []:
        if n.startswith(OURS) and n != but: shutil.rmtree(f"{root}/{n}", ignore_errors=True)


def folders_off():
    was = before()
    if gset("get", *KEY).startswith(OURS):
        gset("set", *KEY, chosen() or was) if (chosen() or was) else gset("reset", *KEY)
    drop()
    if not chosen() and os.path.exists(KEEP + "/icon-theme"): os.unlink(KEEP + "/icon-theme")


def chosen(value=None):
    """The pack picked in the icon packs window"""
    f = KEEP + "/icon-pack"
    if value is None:
        try: return json.load(open(f))["now"]
        except (OSError, ValueError, KeyError): return ""
    try: first = json.load(open(f))["first"]
    except (OSError, ValueError, KeyError):
        first = gset("get", *KEY); first = before() or "" if first.startswith(OURS) else first
    private(KEEP); write(f, json.dumps({"first": first, "now": value}), 0o600)


SAMPLES = [["folder"], ["user-trash"], ["text-x-generic"], ["audio-x-generic"], ["firefox", "web-browser"], ["utilities-terminal", "org.gnome.Terminal"], ["system-file-manager", "org.gnome.Nautilus"], ["preferences-system"], ["accessories-calculator", "org.gnome.Calculator"], ["multimedia-video-player", "vlc"]]


def find(name, icons, deep=0, seen=None):
    """A picture for each of `icons`, nearest to 48. A pack without one takes it from the packs it's built on"""
    d, c = index(name); out = {}; seen = seen or set()
    if not d or name in seen or deep > 5: return out
    seen.add(name); dirs = []
    for s in c.get("Icon Theme", "Directories", fallback="").split(",") + c.get("Icon Theme", "ScaledDirectories", fallback="").split(","):
        s = s.strip()
        if not s or ".." in s or s.startswith("/") or not c.has_section(s) or "symbolic" in s: continue
        try: size = int(c.get(s, "Size", fallback="0"))
        except ValueError: continue
        dirs.append((0 if c.get(s, "Type", fallback="") == "Scalable" else abs(size - 48) + (20 if size < 48 else 0), s))
    dirs.sort()
    for alts in icons:
        for n in alts:
            hit = next((p for _, s in dirs for e in ("svg", "png") if os.path.isfile(p := f"{d}/{s}/{n}.{e}")), None)
            if hit: out[alts[0]] = hit; break
    left = [a for a in icons if a[0] not in out]
    for up in [x.strip() for x in c.get("Icon Theme", "Inherits", fallback="").split(",")] if left else []:
        if up == "hicolor": continue
        out.update({k: v for k, v in find(up, left, deep + 1, seen).items() if k not in out}); left = [a for a in icons if a[0] not in out]
        if not left: break
    return out


def packs():
    l, seen = [], set()
    for p in PLACES:
        for n in sorted(os.listdir(p)) if os.path.isdir(p) else []:
            if n in seen or n.startswith(OURS) or n in ("hicolor", "default", "locolor") or not os.path.isfile(f"{p}/{n}/index.theme"): continue
            seen.add(n); _, c = index(n)
            if not c.has_section("Icon Theme") or not c.get("Icon Theme", "Directories", fallback="") or c.get("Icon Theme", "Hidden", fallback="false").lower() == "true": continue
            own = find(n, SAMPLES)
            if len([k for k in own if own[k].startswith(f"{p}/{n}/")]) == 0 or len(own) < 5: continue        # cursors, and packs with nothing in them
            l.append({"id": n, "name": c.get("Icon Theme", "Name", fallback=n)[:60], "icons": [own[a[0]] for a in SAMPLES if a[0] in own]})
    now = gset("get", *KEY)
    return {"packs": sorted(l, key=lambda x: x["name"].lower()), "now": chosen() or before() or "" if now.startswith(OURS) else now, "changed": bool(chosen())}


def set_pack(name):
    if not pack_dir(name): raise ValueError("no such icon pack")
    chosen(name)
    if gset("get", *KEY).startswith(OURS): gset("set", *KEY, name); before(name); folders(colours())
    else: gset("set", *KEY, name)
    return packs()


def icons_off():
    try: first = json.load(open(KEEP + "/icon-pack"))["first"]
    except (OSError, ValueError, KeyError): return
    os.unlink(KEEP + "/icon-pack"); now = gset("get", *KEY)
    if now.startswith(OURS): gset("set", *KEY, first) if first else gset("reset", *KEY); before(first); folders(colours())
    elif first: gset("set", *KEY, first)
    else: gset("reset", *KEY)


# ---------- a theme for the browser ----------
def png(size, draw):
    raw = b"".join(b"\0" + b"".join(bytes(draw(x, y)) for x in range(size)) for y in range(size))
    def chunk(n, d): return struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def browser(t):
    d = DATA + "/lumen/browser-theme"; os.makedirs(d, exist_ok=True)
    rgb = lambda c: [int(c[i:i + 2], 16) for i in (1, 3, 5)]
    c = {"frame": "surface", "frame_inactive": "surface", "frame_incognito": "bg", "toolbar": "surface2", "tab_text": "text", "tab_background_text": "subtext", "tab_background_text_inactive": "muted", "bookmark_text": "text", "toolbar_text": "text", "toolbar_button_icon": "subtext", "omnibox_background": "bg", "omnibox_text": "text",
         "ntp_background": "bg", "ntp_text": "text", "ntp_link": "accent", "button_background": "surface"}
    m = {"manifest_version": 3, "name": "Lumen, " + re.sub(r"[^\w .-]", "", str(t.get("name", "theme")))[:30].strip(), "version": "1.0", "description": "The colours you have on in Lumen", "icons": {"128": "icon.png"}, "theme": {"colors": {k: rgb(t[v]) for k, v in c.items()}, "tints": {"buttons": [-1, -1, -1]}, "properties": {"ntp_background_alignment": "bottom"}}}
    bg, a = rgb(t["surface2"]), rgb(t["accent"])
    def dot(x, y):
        r = ((x - 63.5) ** 2 + (y - 63.5) ** 2) ** 0.5
        return a + [255] if r < 30 else bg + [255] if r < 62 else [0, 0, 0, 0]
    with open(d + "/icon.png", "wb") as f: f.write(png(128, dot))
    with open(d + "/manifest.json", "w") as f: json.dump(m, f, indent=2)
    return {"folder": d}


def main(a):
    private(KEEP)
    lock = open(KEEP + "/lock", "w"); fcntl.flock(lock, fcntl.LOCK_EX)     # one at a time
    if a[0] == "on" and a[1] == "apps": return apps(Kept("apps"), colours())
    if a[0] == "on" and a[1] == "prompt": return prompt(Kept("prompt"), colours(), a[2])
    if a[0] == "on" and a[1] == "folders": return folders(colours())
    if a[0] == "off":
        notes = []
        if a[1] in ("apps", "all"):
            open_ = [e["name"] for e in Kept("apps").list.values() if e["name"].endswith("tmux.conf")]
            notes += Kept("apps").back(apps_undo)
            for n, s in (("kitty", "USR1"), ("ghostty", "USR2"), ("btop", "USR2")): signal(n, s)
            if open_ and not SANDBOX and shutil.which("tmux"): subprocess.run(["tmux", "source-file", open_[0]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
        if a[1] in ("prompt", "all"): notes += Kept("prompt").back(prompt_undo)
        if a[1] == "all": icons_off()
        if a[1] in ("folders", "all"): folders_off()
        if a[1] == "icons": icons_off()
        return {"did": [a[1]], "left": {}, "notes": notes}
    if a[:2] == ["icons", "list"]: return packs()
    if a[:2] == ["icons", "set"]: return set_pack(a[2])
    if a[0] == "browser": return browser(colours())
    raise ValueError("what?")


if __name__ == "__main__":
    try: print(json.dumps(main(sys.argv[1:])))
    except (OSError, ValueError, IndexError) as e: print(json.dumps({"error": str(e)})); sys.exit(1)
