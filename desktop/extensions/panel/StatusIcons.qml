pragma Singleton

import QtQuick

// The bar and Quick Settings show the same icon for the same state.
QtObject {
    function wifi(connection) {
        if (!connection)
            return "network-wireless-offline-symbolic";
        const level = connection.strength > 75 ? "excellent" : connection.strength > 50 ? "good"
            : connection.strength > 25 ? "ok" : "weak";
        return `network-wireless-signal-${level}-symbolic`;
    }

    function network(readings) {
        return readings.wired ? "network-wired-symbolic" : wifi(readings.wifi);
    }

    // The overlay only knows an icon name, so colour it like its Quick Settings slider.
    readonly property var kinds: [
        [/volume/, "mauve"], [/keyboard/, "peach"], [/brightness/, "yellow"], [/microphone/, "maroon"],
        [/bluetooth/, "sapphire"], [/network/, "teal"], [/power|battery/, "green"]
    ]
    function tint(name) {
        const kind = kinds.find(entry => entry[0].test(name));
        return kind ? Design.colors[kind[1]] : Design.accent;
    }

    function volume(sink) {
        if (!sink || sink.muted || sink.volume === 0)
            return "audio-volume-muted-symbolic";
        const share = sink.volume / 65536;
        return `audio-volume-${share > 0.75 ? "high" : share > 0.25 ? "medium" : "low"}-symbolic`;
    }
}
