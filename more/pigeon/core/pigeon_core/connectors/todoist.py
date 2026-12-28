"""Todoist's to-do lists."""
from .base import Connector, action, field
from .net import api, quote

API = "https://api.todoist.com/api/v1/"


class Todoist(Connector):
    id, name, icon = "todoist", "Todoist", "task_alt"
    about = "Your tasks and projects."
    fields = (field("key", "API token"),)
    steps = ("In Todoist, open Settings, then Integrations, then Developer.", "Copy the API token and paste it here.")

    def _ask(self, path, body=None, method=None, **params):
        return api(API + path, self.name, params, {"Authorization": "Bearer " + self.secret("key")}, body, method=method)

    def _all(self, path, **params):
        out, cursor = [], ""
        for _ in range(10):
            found = self._ask(path, cursor=cursor, limit=200, **params)
            out += found["results"]
            cursor = found.get("next_cursor") or ""
            if not cursor:
                break
        return out

    @staticmethod
    def _task(t):
        return {"id": t["id"], "task": t["content"], "notes": t.get("description", ""), "due": (t.get("due") or {}).get("date", ""), "priority": 5 - t.get("priority", 1), "project": t.get("project_id", "")}

    def check(self):
        return self._ask("user").get("full_name", "")

    @action("The projects")
    def projects(self):
        return [{"id": p["id"], "name": p["name"]} for p in self._all("projects")]

    @action("Open tasks. Priority 1 is the most important", filter="Todoist's filter words, such as today or overdue; everything if left out")
    def tasks(self, filter: str = ""):
        return [self._task(t) for t in (self._all("tasks/filter", query=filter) if filter else self._all("tasks"))]

    @action("Add a task", write=True, task="what to do", due="when, in words such as tomorrow at 5pm", project="a project's id; the inbox if left out")
    def add(self, task: str, due: str = "", project: str = ""):
        return self._task(self._ask("tasks", {"content": task, **({"due_string": due} if due else {}), **({"project_id": project} if project else {})}))

    @action("Tick off a task", write=True, id="its id from tasks")
    def finish(self, id: str):
        self._ask(f"tasks/{quote(id)}/close", method="POST")
        return {"done": True}
