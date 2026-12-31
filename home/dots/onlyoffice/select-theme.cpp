#include <QFileInfo>
#include <QSettings>
#include <cstdio>

int main(int argc, char **argv)
{
    if (argc != 2) {
        std::fputs("Usage: select-theme THEME.json\n", stderr);
        return 2;
    }

    const QFileInfo theme(QString::fromLocal8Bit(argv[1]));
    if (!theme.isFile() || !theme.isReadable()) {
        std::fprintf(stderr, "ONLYOFFICE: could not read theme %s\n", argv[1]);
        return 1;
    }

    QSettings settings(QSettings::NativeFormat, QSettings::UserScope, "onlyoffice", "DesktopEditors");
    const QString key = QStringLiteral("UITheme");
    if (settings.value(key).toString() != theme.absoluteFilePath())
        settings.setValue(key, theme.absoluteFilePath());
    settings.sync();
    if (settings.status() != QSettings::NoError) {
        std::fprintf(stderr, "ONLYOFFICE: could not update %s\n", qPrintable(settings.fileName()));
        return 1;
    }
}
