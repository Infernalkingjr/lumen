"""Lumen, the desktop shell, through its theme file. Its to-do list is Pigeon's: see todo.py."""
import json
from pathlib import Path

from ..account import PigeonError
from .base import Connector, action

THEME = Path.home() / ".config/lumen/current-theme.json"


class Lumen(Connector):
    id, name, icon = "lumen", "Lumen", "light_mode"
    about = "The desktop's colors."
    theme_file = THEME

    def connected(self):
        there = self.theme_file.exists()
        return there, "" if there else "Lumen isn't installed."

    @action("The desktop's current colors")
    def theme(self):
        try:
            return json.loads(self.theme_file.read_text())
        except (OSError, ValueError):
            raise PigeonError("Lumen's theme can't be read right now.") from None
