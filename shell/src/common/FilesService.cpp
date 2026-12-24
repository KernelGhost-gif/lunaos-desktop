// LunaOS Scoped Filesystem Browser Service
// SPDX-License-Identifier: GPL-3.0-only

#include "FilesService.h"

#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QStringList>
#include <QUrl>
#include <QVariantMap>
#include <QVector>

#include <algorithm>

namespace {
constexpr qint64 kMaxPreviewBytes = 65536;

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

bool isImageSuffix(const QString &extLower)
{
    static const QStringList exts{
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("webp"), QStringLiteral("svg"), QStringLiteral("bmp"), QStringLiteral("gif")
    };
    return exts.contains(extLower);
}
} // namespace

FilesService::FilesService(QObject *parent)
    : QObject(parent)
    , m_homePath(QDir::homePath())
    , m_currentPath(QDir::homePath())
{
    // Ensure standard user directories exist cleanly under $HOME.
    for (const auto loc : {
             QStandardPaths::DesktopLocation,
             QStandardPaths::DocumentsLocation,
             QStandardPaths::DownloadLocation,
             QStandardPaths::PicturesLocation,
         }) {
        const QString p = QStandardPaths::writableLocation(loc);
        if (!p.isEmpty()) {
            QDir().mkpath(p);
        }
    }
    reload();
}

QString FilesService::currentName() const
{
    const QString cleanCur = QFileInfo(m_currentPath).absoluteFilePath();
    const QString cleanHome = QFileInfo(m_homePath).absoluteFilePath();
    if (cleanCur == cleanHome) return QStringLiteral("Home");
    const QString name = QFileInfo(m_currentPath).fileName();
    return name.isEmpty() ? m_currentPath : name;
}

bool FilesService::canGoUp() const
{
    return QFileInfo(m_currentPath).absoluteFilePath() != QFileInfo(m_homePath).absoluteFilePath();
}

void FilesService::setShowHidden(bool value)
{
    if (m_showHidden == value) return;
    m_showHidden = value;
    reload();
}

bool FilesService::isInsideHome(const QString &canonicalPath) const
{
    const QString canonicalHome = QFileInfo(m_homePath).canonicalFilePath();
    if (canonicalHome.isEmpty() || canonicalPath.isEmpty()) return false;
    if (canonicalPath == canonicalHome) return true;
    const QString rel = QDir(canonicalHome).relativeFilePath(canonicalPath);
    return rel != QStringLiteral("..") && !rel.startsWith(QStringLiteral("../"));
}

void FilesService::openPlace(const QString &place)
{
    QString target = m_homePath;
    if (place == QStringLiteral("Desktop")) {
        target = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
        if (target.isEmpty()) target = m_homePath + QStringLiteral("/Desktop");
    } else if (place == QStringLiteral("Documents")) {
        target = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
        if (target.isEmpty()) target = m_homePath + QStringLiteral("/Documents");
    } else if (place == QStringLiteral("Downloads")) {
        target = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
        if (target.isEmpty()) target = m_homePath + QStringLiteral("/Downloads");
    } else if (place == QStringLiteral("Pictures")) {
        target = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
        if (target.isEmpty()) target = m_homePath + QStringLiteral("/Pictures");
    }

    if (!QFileInfo::exists(target)) {
        QDir().mkpath(target);
    }
    openPath(target);
}

void FilesService::openPath(const QString &path)
{
    const QFileInfo info(path);
    const QString canonical = info.canonicalFilePath();
    if (!info.exists() || !info.isDir()) {
        setStatus(QStringLiteral("Folder not found: %1").arg(path));
        return;
    }
    if (!isInsideHome(canonical)) {
        setStatus(QStringLiteral("Access scoped to Home directory."));
        m_currentPath = m_homePath;
    } else {
        m_currentPath = canonical;
        setStatus(QString());
    }
    closePreview();
    reload();
}

void FilesService::goUp()
{
    if (!canGoUp()) return;
    QDir dir(m_currentPath);
    if (dir.cdUp()) {
        openPath(dir.absolutePath());
    }
}

void FilesService::refresh()
{
    reload();
}

void FilesService::setFilter(const QString &query)
{
    m_filter = query.trimmed().toLower();
    reload();
}

bool FilesService::createFolder(const QString &name)
{
    const QString clean = name.trimmed();
    if (clean.isEmpty() || clean == QStringLiteral(".") || clean == QStringLiteral("..")
        || clean.contains(u'/') || clean.contains(u'\\')) {
        setStatus(QStringLiteral("Invalid folder name."));
        return false;
    }
    QDir dir(m_currentPath);
    if (dir.exists(clean)) {
        setStatus(QStringLiteral("Already exists: %1").arg(clean));
        return false;
    }
    if (!dir.mkdir(clean)) {
        setStatus(QStringLiteral("Could not create folder: %1").arg(clean));
        return false;
    }
    setStatus(QStringLiteral("Created folder %1").arg(clean));
    reload();
    return true;
}

void FilesService::closePreview()
{
    if (!m_hasPreview) return;
    m_hasPreview = false;
    m_previewTitle.clear();
    m_previewKind.clear();
    m_previewText.clear();
    m_previewUrl.clear();
    emit previewChanged();
}

bool FilesService::openOrPreview(const QString &path)
{
    const QFileInfo info(path);
    const QString canonical = info.canonicalFilePath();
    if (canonical.isEmpty() || !info.exists() || !isInsideHome(canonical)) {
        setStatus(QStringLiteral("Cannot access path outside Home directory."));
        return false;
    }
    if (info.isDir()) {
        openPath(canonical);
        return true;
    }
    if (!info.isFile() || !info.isReadable()) {
        setStatus(QStringLiteral("File is not readable."));
        return false;
    }

    const QString ext = info.suffix().toLower();
    if (isImageSuffix(ext)) {
        m_hasPreview = true;
        m_previewTitle = info.fileName();
        m_previewKind = QStringLiteral("image");
        m_previewText.clear();
        m_previewUrl = QUrl::fromLocalFile(canonical).toString();
        emit previewChanged();
        setStatus(QString());
        return true;
    }

    // Attempt safe bounded UTF-8/text preview before invoking external xdg-open.
    QFile file(canonical);
    if (file.open(QIODevice::ReadOnly)) {
        const QByteArray raw = file.read(kMaxPreviewBytes);
        if (!raw.contains('\0')) {
            m_hasPreview = true;
            m_previewTitle = info.fileName();
            m_previewKind = QStringLiteral("text");
            m_previewText = QString::fromUtf8(raw);
            if (info.size() > kMaxPreviewBytes) {
                m_previewText.append(QStringLiteral("\n\n… (truncated at 64 KB)"));
            }
            m_previewUrl.clear();
            emit previewChanged();
            setStatus(QString());
            return true;
        }
    }

    return openFile(canonical);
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

bool FilesService::openFile(const QString &path)
{
    const QString canonicalPath = QFileInfo(path).canonicalFilePath();
    if (!isInsideHome(canonicalPath) || !QFileInfo(canonicalPath).isFile()) {
        setStatus(QStringLiteral("File outside Home directory or missing."));
        return false;
    }

    const QString xdgOpen = QStandardPaths::findExecutable(QStringLiteral("xdg-open"));
    if (!xdgOpen.isEmpty()) {
        const bool launched = QProcess::startDetached(xdgOpen, { canonicalPath }, m_currentPath);
        setStatus(launched
            ? QStringLiteral("Opened %1").arg(QFileInfo(canonicalPath).fileName())
            : QStringLiteral("Failed to launch handler for %1").arg(QFileInfo(canonicalPath).fileName()));
        return launched;
    }

    const bool ok = QDesktopServices::openUrl(QUrl::fromLocalFile(canonicalPath));
    setStatus(ok
        ? QStringLiteral("Opened %1").arg(QFileInfo(canonicalPath).fileName())
        : QStringLiteral("No external viewer available (install xdg-utils / app)."));
    return ok;
}

void FilesService::reload()
{
    m_entries.clear();
    const QDir dir(m_currentPath);
    QDir::Filters filters = QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot;
    if (m_showHidden) {
        filters |= QDir::Hidden;
    }
    const QFileInfoList list = dir.entryInfoList(filters, QDir::DirsFirst | QDir::Name);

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
        if (m_entries.size() >= 200) {
            break;
        }
    }

    emit directoryChanged();
}

void FilesService::setStatus(const QString &msg)
{
    if (m_statusMessage == msg) return;
    m_statusMessage = msg;
    emit statusChanged();
}
