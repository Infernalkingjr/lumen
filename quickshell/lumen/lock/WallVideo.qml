import QtQuick
import QtMultimedia

Item {
    property alias url: player.source
    property bool playing: false
    onPlayingChanged: playing ? player.play() : player.pause()
    MediaPlayer { id: player; loops: MediaPlayer.Infinite; videoOutput: out; onSourceChanged: { play(); if (!parent?.playing) pause() } }
    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
}
