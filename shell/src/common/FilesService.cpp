// LunaOS Scoped Filesystem Browser Service
// SPDX-License-Identifier: GPL-3.0-only

#include "FilesService.h"

#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QVariantMap>

namespace {
QString formatSize(qint64 bytes)
{
    if (bytes < 1024) return QString::number(bytes) + QStringLiteral(" B");
    if (bytes < 1024 * 1024) return QString::number(bytes / 1024) + QStringLiteral(" KB");
    return QString::number(static_cast<double>(bytes) / (1024.0 * 1024.0), 'f', 1) + QStringLiteral(" MB");
}
}

FilesService::FilesService(QObject *parent)
    : QObject(parent)
    , m_homePath(QDir::homePath())
    , m_currentPath(QDir::homePath())
{
    reload();
}

QString FilesService::currentName() const
{
    const QString name = QFileInfo(m_currentPath).fileName();
    return name.isEmpty() ? QStringLiteral("Home") : name;
}

bool FilesService::canGoUp() const
{
    return QFileInfo(m_currentPath).absoluteFilePath() != QFileInfo(m_homePath).absoluteFilePath();
}

void FilesService::openPlace(const QString &place)
{
    if (place == QStringLiteral("Home")) {
        openPath(m_homePath);
    } else if (place == QStringLiteral("Desktop")) {
        openPath(QStandardPaths::writableLocation(QStandardPaths::DesktopLocation));
    } else if (place == QStringLiteral("Documents")) {
        openPath(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation));
    } else if (place == QStringLiteral("Downloads")) {
        openPath(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
    } else if (place == QStringLiteral("Pictures")) {
        openPath(QStandardPaths::writableLocation(QStandardPaths::PicturesLocation));
    } else {
        openPath(m_homePath);
    }
}

void FilesService::openPath(const QString &path)
{
    const QFileInfo info(path);
    if (!info.exists() || !info.isDir()) {
        // Gracefully stay in home if standard folder does not exist (e.g. headless CI).
        m_currentPath = m_homePath;
    } else {
        m_currentPath = info.absoluteFilePath();
    }
    reload();
}

void FilesService::goUp()
{
    if (!canGoUp()) return;
    QDir dir(m_currentPath);
    if (dir.cdUp()) {
        m_currentPath = dir.absolutePath();
        reload();
    }
}

void FilesService::setFilter(const QString &query)
{
    m_filter = query.trimmed().toLower();
    reload();
}

void FilesService::reload()
{
    m_entries.clear();
    const QDir dir(m_currentPath);
    const QFileInfoList list = dir.entryInfoList(
        QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
        QDir::DirsFirst | QDir::Name);

    for (const QFileInfo &fi : list) {
        if (!m_filter.isEmpty() && !fi.fileName().toLower().contains(m_filter)) {
            continue;
        }
        m_entries.push_back(QVariantMap{
            { "name", fi.fileName() },
            { "path", fi.absoluteFilePath() },
            { "isDir", fi.isDir() },
            { "size", fi.isDir() ? QStringLiteral("Folder") : formatSize(fi.size()) },
            { "modified", fi.lastModified().toString(QStringLiteral("d MMM, HH:mm")) },
        });
        if (m_entries.size() >= 120) {
            break;
        }
    }

    if (m_entries.isEmpty() && m_filter.isEmpty()) {
        m_entries.push_back(QVariantMap{
            { "name", "Welcome Guide.md" }, { "path", "" }, { "isDir", false },
            { "size", "4 KB" }, { "modified", "Today" },
        });
        m_entries.push_back(QVariantMap{
            { "name", "Projects" }, { "path", "" }, { "isDir", true },
            { "size", "Folder" }, { "modified", "Today" },
        });
        m_entries.push_back(QVariantMap{
            { "name", "Wallpapers" }, { "path", "" }, { "isDir", true },
            { "size", "Folder" }, { "modified", "Today" },
        });
    }
    emit directoryChanged();
}
