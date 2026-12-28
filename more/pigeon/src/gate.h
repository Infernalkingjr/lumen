#pragma once

#include <QDir>
#include <QStandardPaths>
#include <QWebEngineUrlRequestInterceptor>

// The second lock on email pages, behind the policy written into each page:
// a message may load its own file, and pictures only from a page made for that.
class Gate : public QWebEngineUrlRequestInterceptor {
    Q_OBJECT

public:
    explicit Gate(const QString &directory, QObject *parent = nullptr)
        : QWebEngineUrlRequestInterceptor(parent), m_directory(QDir::cleanPath(directory) + "/") {}

    static bool allowed(const QUrl &url, bool mainFrame, bool picture, const QUrl &page, const QString &directory) {
        if (url.scheme() == "data" || url == QUrl("about:blank"))
            return true;
        if (url.isLocalFile())
            return mainFrame && QDir::cleanPath(url.toLocalFile()).startsWith(directory);
        const bool web = url.scheme() == "https" || url.scheme() == "http";
        return web && picture && page.path().endsWith("-images.html");
    }

    void interceptRequest(QWebEngineUrlRequestInfo &info) override {
        const auto type = info.resourceType();
        info.block(!allowed(info.requestUrl(), type == QWebEngineUrlRequestInfo::ResourceTypeMainFrame,
                            type == QWebEngineUrlRequestInfo::ResourceTypeImage, info.firstPartyUrl(), m_directory));
    }

private:
    QString m_directory;
};
