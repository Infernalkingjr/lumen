import Quickshell

// A Kept file nobody else on the computer can read
Kept { onSaved: Quickshell.execDetached(["chmod", "600", path]) }
