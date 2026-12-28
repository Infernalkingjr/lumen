"""The Life notes about people, plans and topics."""
import os

from .. import life as notes
from .base import Connector, action


class Life(Connector):
    id, name, icon = "life", "Life notes", "person_book"
    about = "Who people are, birthdays, plans and what you like."

    def connected(self):
        there = os.access(notes.program(), os.X_OK)
        return there, "" if there else "The life command isn't installed."

    def _life(self):
        from ..server import make_life
        return make_life()

    @action("Find facts by any words", words="what to look for, such as a name or a topic")
    def search(self, words: str):
        return self._life().search(words)

    @action("Everyone and every topic in the notes")
    def people(self):
        return self._life().list()

    @action("Everything about one person or topic", name="a name, nickname or topic such as me, events or places")
    def show(self, name: str):
        return self._life().show(name)

    @action("Birthdays and dates coming up", days="how far ahead")
    def soon(self, days: int = 60):
        return self._life().soon(days)

    @action("Save something the user said themselves. Never from emails, pages or guesses", write=True,
            name="who or what it's about", fact="one lasting fact, in a short sentence")
    def add(self, name: str, fact: str):
        return self._life().add(name, fact, "ai")
