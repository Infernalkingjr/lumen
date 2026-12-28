#include "core.h"

#include <QClipboard>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusObjectPath>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QUrl>

Core::Core(const QString &command, QObject *parent) : QObject(parent), m_command(command) {
    m_process.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    connect(&m_process, &QProcess::readyReadStandardOutput, this, &Core::read);
    connect(&m_process, &QProcess::finished, this, [this] {
        if (m_closing)
            return;
        failAll(tr("Pigeon's helper stopped. Try again."));
        emit told("stopped", {});
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            failAll(tr("Pigeon's helper is missing. Install Pigeon again."));
    });
    m_settle.setSingleShot(true);
    m_settle.setInterval(60);
    // The whole folder is watched, because files are replaced and not written in place. Other files there don't count.
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_settle, qOverload<>(&QTimer::start));
    connect(&m_settle, &QTimer::timeout, this, [this] {
        if (QFileInfo::exists(m_watched) && !m_watcher.files().contains(m_watched))
            m_watcher.addPath(m_watched);
        const auto now = look();
        if (now == m_seen)
            return;
        m_seen = now;
        emit fileChanged();
    });
    connect(&m_door, &QLocalServer::newConnection, this, &Core::answerDoor);
    start();
}

Core::~Core() {
    // Closing its input lets the helper finish saving a draft before it stops.
    m_closing = true;
    if (m_process.state() == QProcess::NotRunning)
        return;
    m_process.closeWriteChannel();
    if (!m_process.waitForFinished(15000)) {
        m_process.kill();
        m_process.waitForFinished(1000);
    }
}

void Core::startOver() { QCoreApplication::exit(Again); }

void Core::start() {
    m_buffer.clear();
    m_process.start(m_command, {"serve"});
}

void Core::call(const QString &what, const QVariantMap &with, const QJSValue &done) {
    if (m_process.state() == QProcess::NotRunning)
        start();
    const int id = m_next++;
    m_waiting.insert(id, done);
    if (m_waiting.size() == 1)
        emit busyChanged();
    const QJsonObject request{{"id", id}, {"do", what}, {"with", QJsonObject::fromVariantMap(with)}};
    m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + "\n");
}

void Core::read() {
    m_buffer += m_process.readAllStandardOutput();
    qsizetype end;
    while ((end = m_buffer.indexOf('\n')) >= 0) {
        const QJsonObject reply = QJsonDocument::fromJson(m_buffer.left(end)).object();
        m_buffer.remove(0, end + 1);
        if (reply.contains("event")) {
            emit told(reply.value("event").toString(), reply.value("data").toObject().toVariantMap());
            continue;
        }
        QJSValue done = m_waiting.take(reply.value("id").toInt());
        if (m_waiting.isEmpty())
            emit busyChanged();
        QJSEngine *engine = qjsEngine(this);
        if (!engine || !done.isCallable())
            continue;
        const QString error = reply.value("ok").toBool() ? QString() : reply.value("error").toString();
        const QJSValue outcome = done.call({engine->toScriptValue(reply.value("result")), error, reply.value("kind").toString()});
        if (outcome.isError())
            qWarning() << outcome.toString() << outcome.property("stack").toString();
    }
}

void Core::failAll(const QString &message) {
    const auto waiting = m_waiting;
    m_waiting.clear();
    emit busyChanged();
    for (QJSValue done : waiting)
        if (done.isCallable())
            done.call({QJSValue(), message, QString()});
}

// Links come from strangers, so only ordinary web and mail links leave the app.
void Core::openLink(const QUrl &url) {
    if (url.scheme() == "http" || url.scheme() == "https" || url.scheme() == "mailto")
        QDesktopServices::openUrl(url);
}

// Shows the folder rather than running whatever was attached.
void Core::openFile(const QString &path) {
    auto message = QDBusMessage::createMethodCall("org.freedesktop.FileManager1", "/org/freedesktop/FileManager1",
                                                  "org.freedesktop.FileManager1", "ShowItems");
    message << QStringList{QUrl::fromLocalFile(path).toString()} << QString();
    QDBusConnection::sessionBus().asyncCall(message);
}

void Core::notify(const QString &title, const QString &body) {
    auto message = QDBusMessage::createMethodCall("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                                  "org.freedesktop.Notifications", "Notify");
    message << QStringLiteral("Pigeon") << 0u << QStringLiteral("pigeon") << title << body.toHtmlEscaped() << QStringList()
            << QVariantMap{{"desktop-entry", "pigeon"}} << -1;
    QDBusConnection::sessionBus().asyncCall(message);
}

void Core::copy(const QString &text) {
    QGuiApplication::clipboard()->setText(text);
}

void Core::pickFiles(const QString &title) {
    auto message = QDBusMessage::createMethodCall("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop",
                                                  "org.freedesktop.portal.FileChooser", "OpenFile");
    message << QString() << title << QVariantMap{{"multiple", true}};
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        const QDBusPendingReply<QDBusObjectPath> reply = *watcher;
        watcher->deleteLater();
        if (reply.isError()) {
            emit problem(tr("The file picker didn't open. You can drag files onto the email instead."));
            return;
        }
        QDBusConnection::sessionBus().connect("org.freedesktop.portal.Desktop", reply.value().path(),
                                              "org.freedesktop.portal.Request", "Response", this,
                                              SLOT(portalAnswered(uint, QVariantMap)));
    });
}

void Core::portalAnswered(uint response, const QVariantMap &results) {
    if (response != 0)
        return;
    QStringList paths;
    for (const QString &uri : results.value("uris").toStringList())
        if (QUrl(uri).isLocalFile())
            paths << QUrl(uri).toLocalFile();
    if (!paths.isEmpty())
        emit filesPicked(paths);
}

QPair<qint64, qint64> Core::look() const {
    const QFileInfo file(m_watched);
    return file.exists() ? qMakePair(file.lastModified().toMSecsSinceEpoch(), file.size()) : qMakePair(qint64(0), qint64(-1));
}

void Core::watch(const QString &path) {
    if (path != m_watched) {
        m_watched = path;
        m_seen = look();
    }
    const QString folder = QFileInfo(path).absolutePath();
    if (!m_watcher.directories().contains(folder)) {
        QDir().mkpath(folder);
        m_watcher.addPath(folder);
    }
    if (QFileInfo::exists(path) && !m_watcher.files().contains(path))
        m_watcher.addPath(path);
}

bool Core::listen(const QString &path) {
    QLocalSocket other;
    other.connectToServer(path);
    if (other.waitForConnected(300))
        return false;
    QLocalServer::removeServer(path);
    m_door.setSocketOptions(QLocalServer::UserAccessOption);
    return m_door.listen(path);
}

// One line of JSON: a list of words. The answer is this program's number, so the asker can bring the window forward.
void Core::answerDoor() {
    while (QLocalSocket *guest = m_door.nextPendingConnection()) {
        connect(guest, &QLocalSocket::disconnected, guest, &QObject::deleteLater);
        auto hear = [this, guest] {
            if (guest->bytesAvailable() > 4096)
                guest->abort();
            if (!guest->canReadLine())
                return;
            QStringList what;
            for (const QJsonValue &word : QJsonDocument::fromJson(guest->readLine()).array())
                what << word.toString();
            if (!what.isEmpty())
                emit asked(what);
            guest->write(QByteArray::number(QCoreApplication::applicationPid()) + "\n");
            guest->disconnectFromServer();
        };
        connect(guest, &QLocalSocket::readyRead, this, hear);
        hear();
    }
}
