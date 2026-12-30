import QtQuick
import Quickshell
import ".."

// During a class (and in quiet hours, if you like) Lumen's own lock screen is only the clock: no song, words, weather, cards or line of yours
Scope { LockFile { name: "bare"; text: Classes.inClass || Extras.opt("lockcalm", "quiet") && Hush.why !== "" ? "1" : "0" } }
