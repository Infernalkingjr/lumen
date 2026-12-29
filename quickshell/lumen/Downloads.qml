pragma Singleton
import QtQuick
import QtCore
import Quickshell

// Where downloads go
Singleton { readonly property string url: String(StandardPaths.writableLocation(StandardPaths.DownloadLocation)) }
