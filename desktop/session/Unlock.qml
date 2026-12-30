pragma Singleton

import QtQuick

// Hands the typed password to KDE's checker (PAM). One copy serves every display.
// The checker needs a moment to start, and a pause after a wrong password. KDE's own
// screen loses what you enter meanwhile; here it waits until the checker asks for it.
Item {
    id: unlock
    property string password
    property string message
    // Entered, but not asked for yet.
    property string waiting
    property string sent
    // The checker is starting, has asked, is checking, or has refused and is pausing.
    property string step: "starting"
    readonly property bool busy: !!waiting || step === "checking"

    function submit() {
        // Enter twice is still one try, and each wrong one costs a pause.
        if (!password || (step === "checking" && password === sent))
            return;
        message = "";
        waiting = password;
        send();
    }
    function send() {
        if (step !== "asked" || !waiting)
            return;
        step = "checking";
        sent = waiting;
        waiting = "";
        authenticator.respond(sent);
    }
    function refuse() {
        if (step !== "checking")
            return;
        step = "refused";
        // Anything else in the box was typed since, so it is the next try.
        if (password === sent)
            password = "";
        message = message || qsTr("Wrong password");
    }

    Timer {
        interval: 100
        running: unlock.step === "starting"
        repeat: true
        triggeredOnStart: true
        onTriggered: authenticator.startAuthenticating()
    }

    // Kind 0 is the password. Others are readers, such as fingerprint, left out here.
    Connections {
        target: authenticator
        function onPromptForSecretChanged() {
            if (!authenticator.promptForSecret)
                return;
            unlock.step = "asked";
            // KDE only accepts the answer once this signal has returned.
            Qt.callLater(unlock.send);
        }
        function onLoginFailedDelayStarted(kind) {
            if (kind == 0)
                unlock.refuse();
        }
        function onFailed(kind) {
            if (kind != 0)
                return;
            // A failure before any answer means the checker broke, so replace it.
            if (unlock.step === "asked" || unlock.step === "starting")
                authenticator.stopAuthenticating();
            unlock.refuse();
            unlock.step = "starting";
        }
        function onInfoMessageChanged() { unlock.message = authenticator.infoMessage || unlock.message; }
        function onErrorMessageChanged() { unlock.message = authenticator.errorMessage || unlock.message; }
        function onSucceeded() { Qt.quit(); }
    }
}
