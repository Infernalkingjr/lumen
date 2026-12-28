// Theme watching follows Omacut (MIT, David Heinemeier Hansson).
#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVariantMap>
#include <cmath>

Theme::Theme(const QString &directory, QObject *parent, const QString &hyprctl, const QString &lumenFile)
    : QObject(parent),
      m_directory(directory.isEmpty() ? QDir::homePath() + "/.local/state/omarchy/current" : directory) {
    // Lumen has its own colors, so use them while it's the shell on screen,
    // and Omarchy's otherwise. A test names its own file.
    m_lumenForced = !lumenFile.isEmpty();
    m_lumenFile = m_lumenForced ? lumenFile : QDir::homePath() + "/.config/lumen/current-theme.json";
    m_lumen = m_lumenForced || (directory.isEmpty() && lumenIsRunning());
    if (directory.isEmpty() && !m_lumenForced) {
        m_shellPoll.setInterval(5000);
        connect(&m_shellPoll, &QTimer::timeout, this, [this] {
            if (const bool now = lumenIsRunning(); now != m_lumen) {
                m_lumen = now;
                reload();
            }
        });
        m_shellPoll.start();
    }
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    // Corners follow Hyprland's effective rounding, which themes and personal
    // overrides can both set, so ask hyprctl rather than reading its config.
    // Without Hyprland the corners stay sharp, like Omarchy's default.
    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
              : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                  ? QStandardPaths::findExecutable("hyprctl") : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value = QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput()).object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0)
            return;
        if (value.toInt() != m_radius) {
            m_radius = value.toInt();
            emit changed();
        }
    });
    m_roundingPoll.setInterval(1000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty())
        m_roundingPoll.start();
    reload();
}

Theme::~Theme() {
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
}

void Theme::refreshRounding() {
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning)
        return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
}

QString Theme::readColor(const QString &path, const QString &key, const QString &fallback) {
    QFile file(path);
    if (file.open(QIODevice::ReadOnly)) {
        const QRegularExpression expression("^\\s*" + key + R"re(\s*=\s*["'](#[0-9a-fA-F]{6})["'])re",
                                            QRegularExpression::MultilineOption);
        const auto match = expression.match(QString::fromUtf8(file.readAll()));
        if (match.hasMatch())
            return match.captured(1);
    }
    return fallback;
}

// Black or white, whichever reads on the accent (WCAG relative luminance).
QString Theme::accentForeground() const {
    if (!m_accentForeground.isEmpty())
        return m_accentForeground;
    const QColor c(m_accent);
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };
    const double luminance = .2126 * linear(c.redF()) + .7152 * linear(c.greenF()) + .0722 * linear(c.blueF());
    return luminance > .179 ? "black" : "white";
}

void Theme::reload() {
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);

    // A theme switch replaces symlinks and files, so watch the parents too and
    // re-arm after every change. Watching the nearest existing ancestor means
    // installing Omarchy later works without restarting the app.
    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);

    if (QFileInfo::exists(QFileInfo(m_lumenFile).absolutePath()))
        m_watcher.addPath(QFileInfo(m_lumenFile).absolutePath());
    if (QFileInfo::exists(m_lumenFile))
        m_watcher.addPath(m_lumenFile);

    if (!m_lumen || !readLumen())
        readOmarchy();
    emit changed();
}

bool Theme::lumenIsRunning() {
    for (const QString &pid : QDir("/proc").entryList({"[0-9]*"}, QDir::Dirs)) {
        QFile file("/proc/" + pid + "/cmdline");
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QList<QByteArray> words = file.readAll().split('\0');
        const QByteArray name = words.first().mid(words.first().lastIndexOf('/') + 1);
        if ((name == "qs" || name == "quickshell") && words.contains("lumen"))
            return true;
    }
    return false;
}

static QString mixed(const QColor &a, const QColor &b, double amount) {
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * amount, a.greenF() + (b.greenF() - a.greenF()) * amount,
                            a.blueF() + (b.blueF() - a.blueF()) * amount).name();
}

bool Theme::readLumen() {
    QFile file(m_lumenFile);
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QJsonObject theme = QJsonDocument::fromJson(file.readAll()).object();
    auto color = [&](const char *key) { return theme.value(QLatin1String(key)).toString(); };
    for (const char *key : {"bg", "surface", "surface2", "text", "subtext", "muted", "accent", "onAccent", "red", "green",
                            "yellow", "blue", "magenta", "cyan"})
        if (!QColor::isValidColorName(color(key)))
            return false;  // Half-written; the next change will bring the rest.
    m_accent = color("accent");
    m_accentForeground = color("onAccent");
    m_background = color("bg");
    m_foreground = color("text");
    m_colors = {{"surface", color("surface")}, {"raised", color("surface2")}, {"soft", color("subtext")}, {"faint", color("muted")},
                {"warn", color("red")}, {"red", color("red")}, {"green", color("green")}, {"yellow", color("yellow")},
                {"blue", color("blue")}, {"magenta", color("magenta")}, {"cyan", color("cyan")}, {"muted", color("subtext")},
                {"orange", mixed(QColor(color("red")), QColor(color("yellow")), .55)}, {"pink", mixed(QColor(color("magenta")), QColor(color("red")), .5)},
                {"teal", mixed(QColor(color("cyan")), QColor(color("green")), .5)}};
    return true;
}

void Theme::readOmarchy() {
    const QString file = m_directory + "/theme/colors.toml";
    m_accentForeground.clear();
    m_accent = readColor(file, "accent", "#FFD60A");
    m_background = readColor(file, "background", "#0e0e10");
    m_foreground = readColor(file, "foreground", "#e8e8ea");
    const QColor back(m_background), text(m_foreground);
    const bool dark = back.lightnessF() < .5;
    m_colors = {{"surface", mixed(back, text, .06)}, {"raised", mixed(back, text, .12)}, {"soft", mixed(back, text, .68)},
                {"faint", mixed(back, text, .5)}, {"warn", dark ? "#fa746f" : "#b3261e"}, {"muted", mixed(back, text, .68)},
                {"orange", dark ? "#ea9150" : "#a34d00"}, {"pink", dark ? "#ea86b2" : "#a8326b"}, {"teal", dark ? "#5ec4a0" : "#0a6b55"},
                {"red", dark ? "#fa746f" : "#b3261e"}, {"green", dark ? "#75c26f" : "#2c6e27"}, {"yellow", dark ? "#dea822" : "#7a5900"},
                {"blue", dark ? "#73b4ff" : "#1a5fb4"}, {"magenta", dark ? "#da97f4" : "#8a2fb0"}, {"cyan", dark ? "#4cc9d6" : "#006874"}};
}
