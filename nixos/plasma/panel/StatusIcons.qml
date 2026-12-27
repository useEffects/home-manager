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

    function volume(sink) {
        if (!sink || sink.muted || sink.volume === 0)
            return "audio-volume-muted-symbolic";
        const share = sink.volume / 65536;
        return `audio-volume-${share > 0.75 ? "high" : share > 0.25 ? "medium" : "low"}-symbolic`;
    }
}
