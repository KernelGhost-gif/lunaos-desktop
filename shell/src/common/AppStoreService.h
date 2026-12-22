// LunaOS Real App Store & Local Application Manager
// Discovers real XDG .desktop apps, queries live Flathub API v2, runs real
// Flatpak / apt-cache / sandboxed AppImage operations — zero fake catalog data.
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QHash>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QPointer>
#include <QProcess>
#include <QSet>
#include <QString>
#include <QVariantList>

class AppStoreService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList installedApps READ installedApps NOTIFY installedChanged)
    Q_PROPERTY(QVariantList storeApps READ storeApps NOTIFY storeChanged)
    Q_PROPERTY(QVariantList aptResults READ aptResults NOTIFY aptChanged)
    Q_PROPERTY(bool storeLoading READ storeLoading NOTIFY storeChanged)
    Q_PROPERTY(bool hasNetworkError READ hasNetworkError NOTIFY storeChanged)
    Q_PROPERTY(QString storeStatus READ storeStatus NOTIFY storeChanged)
    Q_PROPERTY(QString aptStatus READ aptStatus NOTIFY aptChanged)
    Q_PROPERTY(bool aptSearching READ aptSearching NOTIFY aptChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY operationChanged)
    Q_PROPERTY(QString busyLabel READ busyLabel NOTIFY operationChanged)
    Q_PROPERTY(QString operationLog READ operationLog NOTIFY operationChanged)
    Q_PROPERTY(QString lastLaunchMessage READ lastLaunchMessage NOTIFY launchMessageChanged)
    Q_PROPERTY(bool flatpakAvailable READ flatpakAvailable CONSTANT)
    Q_PROPERTY(bool aptAvailable READ aptAvailable CONSTANT)
    Q_PROPERTY(bool bwrapAvailable READ bwrapAvailable CONSTANT)
    Q_PROPERTY(bool distroboxAvailable READ distroboxAvailable CONSTANT)
    Q_PROPERTY(bool podmanAvailable READ podmanAvailable CONSTANT)

public:
    explicit AppStoreService(QObject *parent = nullptr);
    ~AppStoreService() override;

    QVariantList installedApps() const { return m_installedApps; }
    QVariantList storeApps() const { return m_storeApps; }
    QVariantList aptResults() const { return m_aptResults; }
    bool storeLoading() const { return m_storeLoading; }
    bool hasNetworkError() const { return m_hasNetworkError; }
    QString storeStatus() const { return m_storeStatus; }
    QString aptStatus() const { return m_aptStatus; }
    bool aptSearching() const { return m_aptSearching; }
    bool busy() const { return m_busy; }
    QString busyLabel() const { return m_busyLabel; }
    QString operationLog() const { return m_operationLog; }
    QString lastLaunchMessage() const { return m_lastLaunchMessage; }

    bool flatpakAvailable() const { return m_flatpakAvailable; }
    bool aptAvailable() const { return m_aptAvailable; }
    bool bwrapAvailable() const { return m_bwrapAvailable; }
    bool distroboxAvailable() const { return m_distroboxAvailable; }
    bool podmanAvailable() const { return m_podmanAvailable; }

    Q_INVOKABLE void refreshInstalled();
    Q_INVOKABLE void fetchPopular();
    Q_INVOKABLE void searchStore(const QString &query);
    Q_INVOKABLE bool launchDesktopApp(const QString &desktopPath);
    Q_INVOKABLE void installFlatpak(const QString &appId);
    Q_INVOKABLE void uninstallFlatpak(const QString &appId);
    Q_INVOKABLE void updateFlatpak();
    Q_INVOKABLE void cancelOperation();
    Q_INVOKABLE void clearLog();
    Q_INVOKABLE void searchApt(const QString &query);
    Q_INVOKABLE bool launchAppImage(const QString &path);

signals:
    void installedChanged();
    void storeChanged();
    void aptChanged();
    void operationChanged();
    void launchMessageChanged();

private:
    void refreshFlatpakIds();
    void refreshStoreInstalledFlags();
    void requestCatalog(const QUrl &url, const QByteArray &postJson, const QString &emptyMessage);
    void appendLog(const QString &text);
    void setLaunchMessage(const QString &msg);
    void startFlatpakOp(const QString &label, const QStringList &args);
    static bool isValidFlatpakId(const QString &appId);
    static QString resolveIconPath(const QString &iconValue, const QString &source);
    static QStringList cleanExecArgs(const QString &execLine);

    QNetworkAccessManager m_nam;
    QPointer<QNetworkReply> m_activeReply;
    QPointer<QProcess> m_opProcess;
    QPointer<QProcess> m_aptProcess;

    QVariantList m_installedApps;
    QHash<QString, QString> m_execByDesktopPath;
    QSet<QString> m_installedFlatpakIds;

    QVariantList m_storeApps;
    bool m_storeLoading = false;
    bool m_hasNetworkError = false;
    QString m_storeStatus = QStringLiteral("Not loaded");

    QVariantList m_aptResults;
    QString m_aptStatus = QStringLiteral("Enter a package name to search Ubuntu / Debian repositories.");
    bool m_aptSearching = false;

    bool m_busy = false;
    QString m_busyLabel;
    QString m_operationLog;
    QString m_lastLaunchMessage;

    bool m_flatpakAvailable = false;
    bool m_aptAvailable = false;
    bool m_bwrapAvailable = false;
    bool m_distroboxAvailable = false;
    bool m_podmanAvailable = false;
};
