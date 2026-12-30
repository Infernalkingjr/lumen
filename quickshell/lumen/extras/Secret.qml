import Quickshell.Io

// The same as Kept, in a file nobody else on the computer can read
Kept {
    id: k
    property Process lock: Process { running: k.name !== ""; command: ["sh", "-c", 'umask 077; mkdir -p "${1%/*}"; [ -e "$1" ] || echo null > "$1"; chmod 600 "$1"', "sh", k.path] }
}
