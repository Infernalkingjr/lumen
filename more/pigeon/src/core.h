#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QJSValue>
#include <QLocalServer>
#include <QObject>
#include <QProcess>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>

// Runs `pigeon serve` and passes questions and answers as lines of JSON. The
// Python side does all the talking to Google; the window never waits for it.
class Core : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // What this window was opened for, such as ["mail", THREAD]. Empty most of the time.
    Q_PROPERTY(QStringList opening MEMBER m_opening CONSTANT)

public:
    explicit Core(const QString &command, QObject *parent = nullptr);
    ~Core() override;

    bool busy() const { return !m_waiting.isEmpty(); }

    // done(result, error, kind): error is empty when it worked. kind is "offline" or "signin" when that's the reason.
    Q_INVOKABLE void call(const QString &what, const QVariantMap &with, const QJSValue &done);
    Q_INVOKABLE void openLink(const QUrl &url);
    Q_INVOKABLE void openFile(const QString &path);
    Q_INVOKABLE void notify(const QString &title, const QString &body);
    Q_INVOKABLE void pickFiles(const QString &title);
    Q_INVOKABLE void copy(const QString &text);
    // Closes the window and opens it fresh, for another account.
    Q_INVOKABLE void startOver();
    static constexpr int Again = 42;

    // Says fileChanged when that file does, whoever writes it and even if it isn't there yet.
    Q_INVOKABLE void watch(const QString &path);
    void setOpening(const QStringList &what) { m_opening = what; }
    // Lets `pigeon open mail THREAD` use this window. The first window that's open answers.
    bool listen(const QString &path);

signals:
    void fileChanged();
    // Something the helper says by itself, such as a call coming in.
    void told(const QString &what, const QVariantMap &data);
    void asked(const QStringList &what);
    void busyChanged();
    void filesPicked(const QStringList &paths);
    void problem(const QString &message);

private slots:
    void portalAnswered(uint response, const QVariantMap &results);

private:
    void start();
    void read();
    void failAll(const QString &message);

    QString m_command;
    QProcess m_process;
    QByteArray m_buffer;
    QHash<int, QJSValue> m_waiting;
    int m_next = 1;
    QStringList m_opening;
    QLocalServer m_door;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
    QString m_watched;
    QPair<qint64, qint64> m_seen;
    QPair<qint64, qint64> look() const;
    void answerDoor();
    bool m_closing = false;
};
