#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QQmlExtensionPlugin>
#include <QtQml/qqml.h>

#include "launcherresults.h"

class PanelStream : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap readings READ readings NOTIFY readingsChanged FINAL)

public:
    explicit PanelStream(QObject *parent = nullptr) : QObject(parent)
    {
        process.setProcessChannelMode(QProcess::ForwardedErrorChannel);
        connect(&process, &QProcess::readyReadStandardOutput, this, [this] {
            while (process.canReadLine()) {
                const auto update = QJsonDocument::fromJson(process.readLine()).object().toVariantMap();
                for (auto it = update.cbegin(); it != update.cend(); ++it)
                    values.insert(it.key(), it.value());
                if (!update.isEmpty())
                    Q_EMIT readingsChanged();
            }
        });
        connect(&process, &QProcess::errorOccurred, this, [this] {
            qWarning() << "Cannot read Catppuccin panel metrics:" << process.errorString();
        });
    }

    ~PanelStream() override
    {
        stop();
    }

    QVariantMap readings() const { return values; }

    Q_INVOKABLE void start(const QString &section)
    {
        if (process.state() != QProcess::NotRunning && process.arguments() == QStringList{section})
            return;
        stop();
        values.clear();
        Q_EMIT readingsChanged();
        if (section == u"vitals" || section == u"media" || section == u"controls")
            process.start(QString::fromUtf8(PANEL_READINGS), {section});
    }

    Q_INVOKABLE void activateWorkspace(const QString &desktop)
    {
        if (desktop.isEmpty())
            return;
        auto request = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.KWin"), QStringLiteral("/VirtualDesktopManager"),
            QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"));
        request << QStringLiteral("org.kde.KWin.VirtualDesktopManager") << QStringLiteral("current")
                << QVariant::fromValue(QDBusVariant(desktop));
        sendRequest(request);
    }

    Q_INVOKABLE void toggleOverview()
    {
        auto request = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/component/kwin"),
            QStringLiteral("org.kde.kglobalaccel.Component"), QStringLiteral("invokeShortcut"));
        request << QStringLiteral("Overview");
        sendRequest(request);
    }

    Q_INVOKABLE void sessionAction(const QString &action)
    {
        if (action == u"lock") {
            sendRequest(QDBusMessage::createMethodCall(
                QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("Lock")));
        } else if (action == u"power") {
            sendRequest(QDBusMessage::createMethodCall(
                QStringLiteral("org.kde.LogoutPrompt"), QStringLiteral("/LogoutPrompt"),
                QStringLiteral("org.kde.LogoutPrompt"), QStringLiteral("promptAll")));
        } else if (action == u"settings") {
            launch(QStringLiteral("systemsettings"), {});
        } else if (action == u"monitor") {
            launch(QStringLiteral("plasma-systemmonitor"), {});
        } else if (action == u"screenshot") {
            launch(QStringLiteral("spectacle"), {QStringLiteral("--region")});
        } else if (action == u"latte" || action == u"mocha") {
            launch(QStringLiteral("plasma-catppuccin"), {action});
        }
    }

Q_SIGNALS:
    void readingsChanged();

private:
    void sendRequest(const QDBusMessage &request)
    {
        auto *result = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request), this);
        connect(result, &QDBusPendingCallWatcher::finished, this, [result] {
            if (result->isError())
                qWarning() << "Cannot perform Plasma panel action:" << result->error().message();
            result->deleteLater();
        });
    }

    static void launch(const QString &program, const QStringList &arguments)
    {
        if (!QProcess::startDetached(program, arguments))
            qWarning() << "Cannot launch Plasma panel action:" << program;
    }

    void stop()
    {
        if (process.state() != QProcess::NotRunning) {
            process.terminate();
            if (!process.waitForFinished(250)) {
                process.kill();
                process.waitForFinished(250);
            }
        }
    }

    QProcess process;
    QVariantMap values;
};

class PanelStreamPlugin final : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

    void registerTypes(const char *uri) override
    {
        qmlRegisterType<PanelStream>(uri, 1, 0, "PanelStream");
        qmlRegisterType<LauncherResults>(uri, 1, 0, "LauncherResults");
    }
};

#include "stream.moc"
