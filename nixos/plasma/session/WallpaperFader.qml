import QtQuick

// Shows and hides the lock screen's controls. KDE's version also blurs and tints the
// artwork behind them; this one leaves it as it is.
Item {
    id: fader
    property Item clock
    property Item mainStack
    property Item footer
    property Item source
    property real factor: 0
    property bool alwaysShowClock: false
    state: "on"

    states: [
        State {
            name: "on"
            PropertyChanges {
                mainStack.opacity: 1
                footer.opacity: 1
                clock.opacity: 1
                clock.shadow.opacity: 0
            }
        },
        State {
            name: "off"
            PropertyChanges {
                mainStack.opacity: 0
                footer.opacity: 0
                clock.opacity: fader.alwaysShowClock ? 1 : 0
                clock.shadow.opacity: 0
            }
        }
    ]
    transitions: Transition {
        NumberAnimation {
            targets: [fader.mainStack, fader.footer, fader.clock]
            property: "opacity"
            duration: 160
            easing.type: Easing.OutCubic
        }
    }
}
