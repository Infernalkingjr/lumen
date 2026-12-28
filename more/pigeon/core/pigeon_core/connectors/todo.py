"""The user's to-do list, for AIs. The list itself is in pigeon_core/todo.py."""
from ..todo import Todo as List
from .base import Connector, action


class Todo(Connector):
    id, name, icon = "todo", "To-do", "checklist"
    about = "Your tasks, the same list as on the desktop."

    def connected(self):
        return True, ""

    @action("Open tasks, late and today first", list="only this list")
    def tasks(self, list: str = ""):
        return List().open(list)

    @action("Add a task", write=True, text="what to do; a date such as friday 5pm is read from it", due="2026-12-25 or 2026-12-25T17:00", list="the list to put it in")
    def add(self, text: str, due: str = "", list: str = ""):
        return List().add(text, due=due, list=list)["task"]

    @action("Mark a task as done", write=True, id="the task's id, from tasks")
    def done(self, id: str):
        return List().tick(id)["task"]
