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

public:
    explicit FilesService(QObject *parent = nullptr);

    QString currentPath() const { return m_currentPath; }
    QString currentName() const;
    QVariantList entries() const { return m_entries; }
    bool canGoUp() const;

    Q_INVOKABLE void openPlace(const QString &place);
    Q_INVOKABLE void openPath(const QString &path);
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void setFilter(const QString &query);

    // Name-only search, bounded by both result count and scan time.
    // Results stay inside the user's home directory; hidden folders are skipped.
    Q_INVOKABLE QVariantList searchFiles(const QString &query) const;
    Q_INVOKABLE bool openFile(const QString &path) const;

signals:
    void directoryChanged();

private:
    void reload();

    QString m_homePath;
    QString m_currentPath;
    QString m_filter;
    QVariantList m_entries;
};
