"""The shape every connector has.

A connector is one class in one file: a name, what it can do, and how to set
it up. Anything marked write=True changes something outside Pigeon. Those stay
off until the user turns them on for that connector.
"""
import inspect

from ..account import PigeonError

KINDS = {str: "string", int: "integer", bool: "boolean"}


def action(about, write=False, **params):
    """Marks a method as something the connector can do. params describes each argument."""
    def mark(method):
        method.action = {"name": method.__name__.rstrip("_"), "about": about, "write": write, "words": params}
        return method
    return mark


def field(key, label, secret=True, optional=False):
    return {"key": key, "label": label, "secret": secret, "optional": optional}


class Connector:
    id = name = about = ""
    icon = "extension"
    fields = ()       # What to paste in to sign in.
    steps = ()        # How to get it.
    item = None       # For lists the user makes: {"one", "many", "label", "secret"}

    def __init__(self, store):
        self.store = store
        self.trial = None  # New keys being tried before they are saved.

    # What it can do ------------------------------------------------------

    @classmethod
    def actions(cls):
        found = []
        for method in [m for kind in reversed(cls.__mro__) for m in vars(kind).values()]:
            if not hasattr(method, "action"):
                continue
            params = []
            for name, p in list(inspect.signature(method).parameters.items())[1:]:
                needed = p.default is inspect.Parameter.empty
                params.append({"name": name, "about": method.action["words"].get(name, ""), "kind": KINDS[p.annotation],
                               "required": needed, **({} if needed or p.default == "" else {"default": p.default})})
            found.append({**{k: method.action[k] for k in ("name", "about", "write")}, "params": params, "method": method.__name__})
        return found

    def find(self, name):
        wanted = next((a for a in self.actions() if a["name"] == name), None)
        if not wanted:
            raise PigeonError(f"{self.name} can't do \"{name}\". It can: {', '.join(a['name'] for a in self.actions())}.")
        return wanted

    def arguments(self, wanted, given):
        """Check what was passed in. Words from a terminal become numbers where needed."""
        known = {p["name"]: p for p in wanted["params"]}
        for name in given:
            if name not in known:
                raise PigeonError(f"{wanted['name']} doesn't take \"{name}\". It takes: {', '.join(known) or 'nothing'}.")
        out = {}
        for name, p in known.items():
            value = given.get(name)
            if value is None or value == "" and p["required"]:
                if p["required"]:
                    raise PigeonError(f"{wanted['name']} needs {name}: {p['about']}")
                continue
            if p["kind"] == "integer":
                try:
                    value = int(value)
                except (TypeError, ValueError):
                    raise PigeonError(f"{name} has to be a whole number.") from None
            elif p["kind"] == "boolean":
                value = value if isinstance(value, bool) else str(value).lower() in ("1", "true", "yes", "on")
            elif not isinstance(value, (str, int, float)) or isinstance(value, bool):
                raise PigeonError(f"{name} has to be text.")
            else:
                value = str(value)
            out[name] = value
        return out

    def run(self, name, given=None):
        wanted = self.find(name)
        settings = self.store.settings(self.id)
        if settings.get("off"):
            raise PigeonError(f"{self.name} is turned off in Pigeon.")
        if wanted["write"] and not settings.get("writes"):
            raise PigeonError(f"{self.name} may only read. To allow changes, the user can switch it on in Pigeon's Connections page.")
        connected, detail = self.connected()
        if not connected:
            raise PigeonError(f"{self.name} isn't connected. {detail}".strip())
        return getattr(self, wanted["method"])(**self.arguments(wanted, given or {}))

    # Being connected -----------------------------------------------------

    def secret(self, key):
        if self.trial is not None:
            return self.trial.get(key, "")
        return self.store.keyring.get(self.id, key)

    def setting(self, key, default=""):
        return self.store.settings(self.id).get(key, default)

    def items(self):
        return [i for i in self.setting("items", []) if isinstance(i, dict) and i.get("name")]

    def picked(self, name):
        """One of the user's own items, by name."""
        for i in self.items():
            if i["name"].lower() == name.strip().lower():
                return i
        raise PigeonError(f"There's no {self.item['one']} called {name}. There is: {', '.join(i['name'] for i in self.items())}.")

    def connected(self):
        """(whether it can be used, a few words about it), without going online."""
        if self.item:
            count = len(self.items())
            return count > 0, f"{count} {self.item['one'] if count == 1 else self.item['many']}" if count else f"Add a {self.item['one']} first."
        if self.fields:
            done = any(self.secret(f["key"]) for f in self.fields) and all(f["optional"] or self.secret(f["key"]) for f in self.fields)
            return done, self.setting("as") if done else "Not set up yet."
        return True, ""

    def check(self):
        """Ask the service whether the keys work. Returns who it's signed in as."""
        return ""

    def prepare(self, value):
        """Check a new item. Returns the value to keep."""
        return value

    def describe(self):
        settings = self.store.settings(self.id)
        connected, detail = self.connected()
        off = bool(settings.get("off"))
        actions = [{k: a[k] for k in ("name", "about", "write", "params")} for a in self.actions()]
        return {"id": self.id, "name": self.name, "icon": self.icon, "about": self.about,
                "connected": connected and not off, "off": off, "detail": "Turned off." if off else detail,
                "writes": bool(settings.get("writes")), "canWrite": any(a["write"] for a in actions),
                "fields": list(self.fields), "steps": list(self.steps), "item": self.item,
                # A private address stays in the keyring; only its name is shown.
                "items": [{"name": i["name"], "value": i.get("value", "")} for i in self.items()] if self.item else [], "actions": actions}
