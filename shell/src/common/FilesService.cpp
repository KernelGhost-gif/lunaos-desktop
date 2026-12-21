// LunaOS Scoped Filesystem Browser Service
// SPDX-License-Identifier: GPL-3.0-only

#include "FilesService.h"

#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>
#include <QStringList>
#include <QVariantMap>
#include <QVector>

#include <algorithm>

namespace {
QString formatSize(qint64 bytes)
{
    if (bytes < 1024) return QString::number(bytes) + QStringLiteral(" B");
    if (bytes < 1024 * 1024) return QString::number(bytes / 1024) + QStringLiteral(" KB");
    return QString::number(static_cast<double>(bytes) / (1024.0 * 1024.0), 'f', 1) + QStringLiteral(" MB");
}

bool skipSearchDirectory(const QString &name)
{
    static const QStringList excluded{
        QStringLiteral("node_modules"),
        QStringLiteral(".git"),
        QStringLiteral("target"),
        QStringLiteral("build"),
        QStringLiteral("venv"),
        QStringLiteral(".venv")
    };
    return excluded.contains(name);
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

QVariantList FilesService::searchFiles(const QString &query) const
{
    const QString needle = query.trimmed();
    if (needle.size() < 2) {
        return {};
    }

    struct Match {
        int rank;
        QVariantMap value;
    };

    QVector<Match> matches;
    QStringList pendingDirectories{m_homePath};
    QElapsedTimer budget;
    budget.start();

    int scannedEntries = 0;
    constexpr int maxScannedEntries = 6000;
    constexpr int maxResults = 24;
    constexpr qint64 maxSearchMilliseconds = 90;

    while (!pendingDirectories.isEmpty()
           && scannedEntries < maxScannedEntries
           && matches.size() < maxResults
           && budget.elapsed() < maxSearchMilliseconds) {
        const QString currentPath = pendingDirectories.takeLast();
        const QDir directory(currentPath);
        const QFileInfoList children = directory.entryInfoList(
            QDir::AllEntries | QDir::NoDotAndDotDot,
            QDir::DirsFirst | QDir::Name);

        for (const QFileInfo &info : children) {
            ++scannedEntries;
            if (info.isHidden() || info.isSymLink()) {
                continue;
            }

            if (info.isDir()) {
                if (!skipSearchDirectory(info.fileName())) {
                    pendingDirectories.append(info.absoluteFilePath());
                }
            } else if (info.isFile() && info.isReadable()
                       && info.fileName().contains(needle, Qt::CaseInsensitive)) {
                const QString relativePath = QDir(m_homePath).relativeFilePath(info.absoluteFilePath());
                const QString extension = info.suffix().left(8).toUpper();
                const QString badge = extension.isEmpty() ? QStringLiteral("FILE") : extension;

                matches.append(Match{
                    info.fileName().startsWith(needle, Qt::CaseInsensitive) ? 0 : 1,
                    QVariantMap{
                        { QStringLiteral("id"), QStringLiteral("file:") + info.absoluteFilePath() },
                        { QStringLiteral("title"), info.fileName() },
                        { QStringLiteral("sub"), relativePath },
                        { QStringLiteral("badge"), badge },
                        { QStringLiteral("icon"), QStringLiteral("../assets/app-icons/files.svg") },
                        { QStringLiteral("kind"), QStringLiteral("file") },
                        { QStringLiteral("path"), info.absoluteFilePath() },
                        { QStringLiteral("modified"), info.lastModified().toString(QStringLiteral("d MMM, HH:mm")) }
                    }
                });
            }

            if (scannedEntries >= maxScannedEntries
                || matches.size() >= maxResults
                || budget.elapsed() >= maxSearchMilliseconds) {
                break;
            }
        }
    }

    std::stable_sort(matches.begin(), matches.end(), [](const Match &a, const Match &b) {
        return a.rank < b.rank;
    });

    QVariantList results;
    results.reserve(matches.size());
    for (const Match &match : matches) {
        results.append(match.value);
    }
    return results;
}

bool FilesService::openFile(const QString &path) const
{
    const QString canonicalHome = QFileInfo(m_homePath).canonicalFilePath();
    const QString canonicalPath = QFileInfo(path).canonicalFilePath();
    if (canonicalHome.isEmpty() || canonicalPath.isEmpty() || !QFileInfo(canonicalPath).isFile()) {
        return false;
    }

    // Do not let a stale or forged result escape the home-folder search scope.
    const QString relative = QDir(canonicalHome).relativeFilePath(canonicalPath);
    if (relative == QStringLiteral("..") || relative.startsWith(QStringLiteral("../"))) {
        return false;
    }

    return QDesktopServices::openUrl(QUrl::fromLocalFile(canonicalPath));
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
