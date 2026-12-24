// LunaOS Scoped Filesystem Browser Service (for Files app and Spotlight)
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

class FilesService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY directoryChanged)
    Q_PROPERTY(QString currentName READ currentName NOTIFY directoryChanged)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY directoryChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY directoryChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY directoryChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusChanged)
    Q_PROPERTY(bool hasPreview READ hasPreview NOTIFY previewChanged)
    Q_PROPERTY(QString previewTitle READ previewTitle NOTIFY previewChanged)
    Q_PROPERTY(QString previewKind READ previewKind NOTIFY previewChanged)
    Q_PROPERTY(QString previewText READ previewText NOTIFY previewChanged)
    Q_PROPERTY(QString previewUrl READ previewUrl NOTIFY previewChanged)

public:
    explicit FilesService(QObject *parent = nullptr);

    QString currentPath() const { return m_currentPath; }
    QString currentName() const;
    QVariantList entries() const { return m_entries; }
    bool canGoUp() const;
    bool showHidden() const { return m_showHidden; }
    QString statusMessage() const { return m_statusMessage; }
    bool hasPreview() const { return m_hasPreview; }
    QString previewTitle() const { return m_previewTitle; }
    QString previewKind() const { return m_previewKind; }
    QString previewText() const { return m_previewText; }
    QString previewUrl() const { return m_previewUrl; }

    void setShowHidden(bool value);

    Q_INVOKABLE void openPlace(const QString &place);
    Q_INVOKABLE void openPath(const QString &path);
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setFilter(const QString &query);
    Q_INVOKABLE bool createFolder(const QString &name);
    Q_INVOKABLE void closePreview();
    Q_INVOKABLE bool openOrPreview(const QString &path);

    // Name-only search, bounded by both result count and scan time.
    // Results stay inside the user's home directory; hidden folders are skipped.
    Q_INVOKABLE QVariantList searchFiles(const QString &query) const;
    Q_INVOKABLE bool openFile(const QString &path);

signals:
    void directoryChanged();
    void statusChanged();
    void previewChanged();

private:
    void reload();
    void setStatus(const QString &msg);
    bool isInsideHome(const QString &canonicalPath) const;

    QString m_homePath;
    QString m_currentPath;
    QString m_filter;
    bool m_showHidden = false;
    QVariantList m_entries;
    QString m_statusMessage;
    bool m_hasPreview = false;
    QString m_previewTitle;
    QString m_previewKind;
    QString m_previewText;
    QString m_previewUrl;
};
