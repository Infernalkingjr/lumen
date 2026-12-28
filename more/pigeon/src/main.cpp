// Pigeon — Gmail and Google Calendar in one window.

#include <QCoreApplication>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QUrl>
#include <QQuickWebEngineProfile>
#include <QQuickWindow>
#include <QtWebEngineQuick>

#include <unistd.h>

#include <QFontDatabase>

#include "core.h"
#include "gate.h"
#include "theme.h"
#include "translator.h"

static int run(int argc, char *argv[]) {
    QtWebEngineQuick::initialize();
    // Lets the desktop show, blurred, through the window.
    QQuickWindow::setDefaultAlphaBuffer(true);
    QGuiApplication app(argc, argv);
    app.setApplicationName("pigeon");
    app.setApplicationVersion("0.1.0");
    app.setDesktopFileName("pigeon");
    app.setWindowIcon(QIcon::fromTheme("pigeon"));
    QQuickStyle::setStyle("Basic");
    // Lumen's font, where it's installed.
    if (QFontDatabase::hasFamily("Inter")) {
        QFont font = app.font();
        font.setFamily("Inter");
        app.setFont(font);
    }

    Translator translator;
    app.installTranslator(&translator);
    Theme theme;

    // Beside the app once installed, in bin/ while it's being worked on.
    QString command = app.applicationDirPath() + "/pigeon";
    if (!QFileInfo(command).isExecutable())
        command = app.applicationDirPath() + "/../bin/pigeon";
    Core core(command);

    const bool demo = !qEnvironmentVariableIsEmpty("PIGEON_DEMO");
    const QString views = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
                          + (demo ? "/pigeon-demo/view" : "/pigeon/view");
    // Off the record: emails can't leave cookies or a cache behind.
    QQuickWebEngineProfile profile;
    profile.setOffTheRecord(true);
    Gate gate(views);
    profile.setUrlRequestInterceptor(&gate);

    QString mailto;
    for (const QString &argument : app.arguments().mid(1))
        if (argument.startsWith("mailto:"))
            mailto = argument;
    if (mailto.isEmpty())
        core.setOpening(app.arguments().mid(1));
    core.listen(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + (demo ? "/pigeon-demo.sock" : "/pigeon.sock"));

    int code;
    {
        QQmlApplicationEngine engine;
        QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("core", &core);
        engine.rootContext()->setContextProperty("mailProfile", &profile);
        engine.rootContext()->setContextProperty("startMailto", mailto);
        QQmlEngine::setObjectOwnership(&core, QQmlEngine::CppOwnership);
        engine.load(QUrl("qrc:/Main.qml"));
        if (engine.rootObjects().isEmpty())
            return 1;
        code = app.exec();
    }
    return code;
}

int main(int argc, char *argv[]) {
    char *name = argv[0];
    const int code = run(argc, argv);
    if (code != Core::Again)
        return code;
    // Another account: all of it again, from the start.
    char *again[] = {name, nullptr};
    execv("/proc/self/exe", again);
    return 1;
}
