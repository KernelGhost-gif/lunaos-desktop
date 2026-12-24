// LunaOS Real App Store & Local Application Manager
// SPDX-License-Identifier: GPL-3.0-only

#include "AppStoreService.h"
#include "DesktopEntryParser.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <QVariantMap>

#include <algorithm>

namespace {
constexpr int kMaxInstalledApps = 300;
constexpr int kMaxAptResults = 40;
constexpr int kMaxLogChars = 16000;
constexpr int kNetworkTimeoutMs = 6000;

QStringList applicationDirs()
{
    QStringList dirs;
    const QString userApps = QStandardPaths::writableLocation(QStandardPaths::ApplicationsLocation);
    if (!userApps.isEmpty()) dirs << userApps;
    dirs << QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications")
         << QStringLiteral("/var/lib/flatpak/exports/share/applications")
         << QStringLiteral("/usr/local/share/applications")
         << QStringLiteral("/usr/share/applications");
    dirs.removeDuplicates();
    return dirs;
}

QVariantMap parseDesktopFile(const QString &filePath, const QString &source)
{
    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) return {};

    const QByteArray raw = file.read(static_cast<qint64>(luna::desktop_entry::kMaxInputBytes) + 1);
    if (static_cast<std::size_t>(raw.size()) > luna::desktop_entry::kMaxInputBytes) return {};

    const auto parsed = luna::desktop_entry::parse(
        std::string_view(raw.constData(), static_cast<std::size_t>(raw.size())));
    if (!parsed
        || parsed->type != "Application"
        || parsed->noDisplay
        || parsed->hidden
        || parsed->name.empty()
        || parsed->exec.empty()) {
        return {};
    }

    const auto toQString = [](const std::string &value) {
        return QString::fromUtf8(value.data(), static_cast<qsizetype>(value.size()));
    };
    const QFileInfo fi(filePath);
    const QString desktopId = fi.completeBaseName();

    return QVariantMap{
        { QStringLiteral("name"), toQString(parsed->name) },
        { QStringLiteral("comment"), toQString(parsed->comment) },
        { QStringLiteral("exec"), toQString(parsed->exec) },
        { QStringLiteral("categories"), toQString(parsed->categories) },
        { QStringLiteral("icon"), toQString(parsed->icon) },
        { QStringLiteral("source"), source },
        { QStringLiteral("desktopPath"), fi.absoluteFilePath() },
        { QStringLiteral("appId"), desktopId },
    };
}

QString sanitizeSandboxName(const QString &baseName)
{
    QString out = baseName;
    out.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9._-]")), QStringLiteral("_"));
    if (out.isEmpty() || out == QStringLiteral(".") || out == QStringLiteral("..")) {
        out = QStringLiteral("app");
    }
    return out.left(64);
}
} // namespace

AppStoreService::AppStoreService(QObject *parent)
    : QObject(parent)
    , m_flatpakAvailable(!QStandardPaths::findExecutable(QStringLiteral("flatpak")).isEmpty())
    , m_aptAvailable(!QStandardPaths::findExecutable(QStringLiteral("apt-cache")).isEmpty())
    , m_bwrapAvailable(!QStandardPaths::findExecutable(QStringLiteral("bwrap")).isEmpty())
    , m_distroboxAvailable(!QStandardPaths::findExecutable(QStringLiteral("distrobox")).isEmpty())
    , m_podmanAvailable(!QStandardPaths::findExecutable(QStringLiteral("podman")).isEmpty())
{
    refreshInstalled();
    fetchPopular();
}

AppStoreService::~AppStoreService()
{
    if (m_activeReply) {
        m_activeReply->abort();
        m_activeReply->deleteLater();
    }
    if (m_opProcess && m_opProcess->state() != QProcess::NotRunning) {
        m_opProcess->kill();
        m_opProcess->waitForFinished(500);
    }
    if (m_aptProcess && m_aptProcess->state() != QProcess::NotRunning) {
        m_aptProcess->kill();
        m_aptProcess->waitForFinished(500);
    }
}

bool AppStoreService::isValidFlatpakId(const QString &appId)
{
    static const QRegularExpression re(QStringLiteral("^[A-Za-z0-9][A-Za-z0-9_.-]{1,126}[A-Za-z0-9]$"));
    return re.match(appId).hasMatch() && !appId.contains(QStringLiteral(".."));
}

QString AppStoreService::resolveIconPath(const QString &iconValue, const QString &source)
{
    if (iconValue.isEmpty()) return {};
    if (iconValue.startsWith(u'/')) {
        const QFileInfo fi(iconValue);
        return (fi.exists() && fi.isFile()) ? QUrl::fromLocalFile(fi.absoluteFilePath()).toString() : QString();
    }

    QStringList roots;
    if (source == QStringLiteral("Flatpak")) {
        roots << QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/icons/hicolor")
              << QStringLiteral("/var/lib/flatpak/exports/share/icons/hicolor");
    }
    roots << QDir::homePath() + QStringLiteral("/.local/share/icons/hicolor")
          << QStringLiteral("/usr/share/icons/hicolor");

    static const QStringList sizes{
        QStringLiteral("scalable"),
        QStringLiteral("128x128"),
        QStringLiteral("64x64"),
        QStringLiteral("48x48")
    };
    static const QStringList exts{ QStringLiteral(".svg"), QStringLiteral(".png") };

    for (const QString &root : roots) {
        for (const QString &sz : sizes) {
            for (const QString &ext : exts) {
                const QString candidate = root + u'/' + sz + QStringLiteral("/apps/") + iconValue + ext;
                if (QFileInfo::exists(candidate)) {
                    return QUrl::fromLocalFile(candidate).toString();
                }
            }
        }
    }

    const QString pixmapPng = QStringLiteral("/usr/share/pixmaps/") + iconValue + QStringLiteral(".png");
    if (QFileInfo::exists(pixmapPng)) return QUrl::fromLocalFile(pixmapPng).toString();
    const QString pixmapSvg = QStringLiteral("/usr/share/pixmaps/") + iconValue + QStringLiteral(".svg");
    if (QFileInfo::exists(pixmapSvg)) return QUrl::fromLocalFile(pixmapSvg).toString();
    return {};
}

QStringList AppStoreService::cleanExecArgs(const QString &execLine)
{
    const QStringList rawArgs = QProcess::splitCommand(execLine);
    QStringList args;
    args.reserve(rawArgs.size());
    for (const QString &part : rawArgs) {
        if (part.size() == 2 && part.startsWith(u'%')) {
            const QChar c = part.at(1);
            if (QStringLiteral("fFuUickdDnNvm").contains(c)) {
                continue;
            }
        }
        args.append(part);
    }
    return args;
}

void AppStoreService::refreshFlatpakIds()
{
    m_installedFlatpakIds.clear();
    if (!m_flatpakAvailable) return;

    QProcess proc;
    proc.start(QStringLiteral("flatpak"), { QStringLiteral("list"), QStringLiteral("--app"), QStringLiteral("--columns=application") });
    if (!proc.waitForFinished(2500)) {
        proc.kill();
        return;
    }
    if (proc.exitCode() != 0) return;
    const QList<QByteArray> lines = proc.readAllStandardOutput().split('\n');
    for (const QByteArray &raw : lines) {
        const QString id = QString::fromUtf8(raw).trimmed();
        if (!id.isEmpty() && isValidFlatpakId(id)) {
            m_installedFlatpakIds.insert(id);
        }
    }
}

void AppStoreService::refreshInstalled()
{
    refreshFlatpakIds();
    m_installedApps.clear();
    m_execByDesktopPath.clear();

    QSet<QString> seenFilenames;
    QVector<QVariantMap> found;

    for (const QString &dirPath : applicationDirs()) {
        const QDir dir(dirPath);
        if (!dir.exists()) continue;

        const QString source = dirPath.contains(QStringLiteral("/flatpak/"))
            ? QStringLiteral("Flatpak")
            : (dirPath.startsWith(QDir::homePath()) ? QStringLiteral("User") : QStringLiteral("System"));

        const QFileInfoList entries = dir.entryInfoList({ QStringLiteral("*.desktop") }, QDir::Files | QDir::Readable, QDir::Name);
        for (const QFileInfo &fi : entries) {
            // Higher-precedence XDG dirs override lower ones by filename.
            if (seenFilenames.contains(fi.fileName())) continue;
            QVariantMap parsed = parseDesktopFile(fi.absoluteFilePath(), source);
            if (parsed.isEmpty()) continue;

            seenFilenames.insert(fi.fileName());
            const QString desktopPath = parsed.value(QStringLiteral("desktopPath")).toString();
            const QString execLine = parsed.take(QStringLiteral("exec")).toString();
            const QString iconName = parsed.take(QStringLiteral("icon")).toString();
            parsed.insert(QStringLiteral("iconPath"), resolveIconPath(iconName, source));

            if (source == QStringLiteral("Flatpak")) {
                const QString fpId = parsed.value(QStringLiteral("appId")).toString();
                if (isValidFlatpakId(fpId)) m_installedFlatpakIds.insert(fpId);
            }

            m_execByDesktopPath.insert(desktopPath, execLine);
            found.append(parsed);
            if (found.size() >= kMaxInstalledApps) break;
        }
        if (found.size() >= kMaxInstalledApps) break;
    }

    std::sort(found.begin(), found.end(), [](const QVariantMap &a, const QVariantMap &b) {
        return QString::compare(a.value(QStringLiteral("name")).toString(),
                                b.value(QStringLiteral("name")).toString(),
                                Qt::CaseInsensitive) < 0;
    });

    m_installedApps.reserve(found.size());
    for (const QVariantMap &item : found) {
        m_installedApps.append(item);
    }

    refreshStoreInstalledFlags();
    emit installedChanged();
}

void AppStoreService::refreshStoreInstalledFlags()
{
    bool changed = false;
    for (int i = 0; i < m_storeApps.size(); ++i) {
        QVariantMap m = m_storeApps.at(i).toMap();
        const QString appId = m.value(QStringLiteral("appId")).toString();
        const bool isInstalled = m_installedFlatpakIds.contains(appId);
        if (m.value(QStringLiteral("installed")).toBool() != isInstalled) {
            m.insert(QStringLiteral("installed"), isInstalled);
            m_storeApps[i] = m;
            changed = true;
        }
    }
    if (changed) emit storeChanged();
}

void AppStoreService::fetchPopular()
{
    requestCatalog(
        QUrl(QStringLiteral("https://flathub.org/api/v2/collection/popular?page=1&per_page=18")),
        QByteArray(),
        QStringLiteral("Flathub returned no popular apps."));
}

void AppStoreService::searchStore(const QString &query)
{
    const QString trimmed = query.trimmed().left(120);
    if (trimmed.isEmpty()) {
        fetchPopular();
        return;
    }
    const QJsonObject payload{ { QStringLiteral("query"), trimmed } };
    requestCatalog(
        QUrl(QStringLiteral("https://flathub.org/api/v2/search")),
        QJsonDocument(payload).toJson(QJsonDocument::Compact),
        QStringLiteral("No Flathub apps matched \"%1\".").arg(trimmed));
}

void AppStoreService::requestCatalog(const QUrl &url, const QByteArray &postJson, const QString &emptyMessage)
{
    if (m_activeReply) {
        m_activeReply->abort();
        m_activeReply->deleteLater();
        m_activeReply = nullptr;
    }

    m_storeLoading = true;
    m_hasNetworkError = false;
    m_storeStatus = QStringLiteral("Contacting Flathub…");
    emit storeChanged();

    QNetworkRequest req(url);
    req.setTransferTimeout(kNetworkTimeoutMs);
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("LunaOS-Desktop/0.1"));
    req.setRawHeader("Accept", "application/json");

    QNetworkReply *reply = nullptr;
    if (postJson.isEmpty()) {
        reply = m_nam.get(req);
    } else {
        req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
        reply = m_nam.post(req, postJson);
    }
    m_activeReply = reply;

    connect(reply, &QNetworkReply::finished, this, [this, reply, emptyMessage] {
        if (m_activeReply != reply) {
            reply->deleteLater();
            return;
        }
        m_activeReply = nullptr;
        m_storeLoading = false;

        if (reply->error() != QNetworkReply::NoError) {
            m_storeApps.clear();
            m_hasNetworkError = true;
            m_storeStatus = QStringLiteral("Offline — could not reach Flathub (%1)").arg(reply->errorString());
            reply->deleteLater();
            emit storeChanged();
            return;
        }

        const QByteArray raw = reply->readAll();
        reply->deleteLater();

        const QJsonDocument doc = QJsonDocument::fromJson(raw);
        if (!doc.isObject()) {
            m_storeApps.clear();
            m_hasNetworkError = true;
            m_storeStatus = QStringLiteral("Unexpected response from Flathub API.");
            emit storeChanged();
            return;
        }

        const QJsonArray hits = doc.object().value(QStringLiteral("hits")).toArray();
        QVariantList next;
        next.reserve(qMin(hits.size(), 24));
        for (const QJsonValue &v : hits) {
            if (!v.isObject()) continue;
            const QJsonObject o = v.toObject();
            QString appId = o.value(QStringLiteral("app_id")).toString();
            if (appId.isEmpty()) appId = o.value(QStringLiteral("id")).toString();
            if (!isValidFlatpakId(appId)) continue;

            const QString name = o.value(QStringLiteral("name")).toString().trimmed();
            if (name.isEmpty()) continue;

            QString summary = o.value(QStringLiteral("summary")).toString().trimmed();
            if (summary.isEmpty()) summary = o.value(QStringLiteral("description")).toString().trimmed();

            QString iconUrl = o.value(QStringLiteral("icon")).toString().trimmed();
            if (!iconUrl.isEmpty() && QUrl(iconUrl).scheme() != QStringLiteral("https")) {
                iconUrl.clear();
            }

            next.append(QVariantMap{
                { QStringLiteral("appId"), appId },
                { QStringLiteral("name"), name },
                { QStringLiteral("summary"), summary },
                { QStringLiteral("developer"), o.value(QStringLiteral("developer_name")).toString().trimmed() },
                { QStringLiteral("verified"), o.value(QStringLiteral("verification_verified")).toBool(false) },
                { QStringLiteral("icon"), iconUrl },
                { QStringLiteral("installed"), m_installedFlatpakIds.contains(appId) },
            });
            if (next.size() >= 24) break;
        }

        m_storeApps = next;
        m_hasNetworkError = false;
        m_storeStatus = next.isEmpty()
            ? emptyMessage
            : QStringLiteral("Flathub · %1 apps").arg(next.size());
        emit storeChanged();
    });
}

bool AppStoreService::launchDesktopApp(const QString &desktopPath)
{
    const auto it = m_execByDesktopPath.constFind(desktopPath);
    if (it == m_execByDesktopPath.constEnd()) {
        setLaunchMessage(QStringLiteral("App entry is no longer in the scanned catalog. Refresh Installed."));
        return false;
    }

    const QStringList args = cleanExecArgs(it.value());
    if (args.isEmpty()) {
        setLaunchMessage(QStringLiteral("Invalid Exec entry in .desktop file."));
        return false;
    }

    const QString program = args.first();
    const QString resolved = program.startsWith(u'/')
        ? (QFileInfo(program).isExecutable() ? program : QString())
        : QStandardPaths::findExecutable(program);
    if (resolved.isEmpty()) {
        setLaunchMessage(QStringLiteral("Executable not found: %1").arg(program));
        return false;
    }

    QProcess process;
    process.setProgram(resolved);
    process.setArguments(args.mid(1));
    process.setWorkingDirectory(QDir::homePath());

    QProcessEnvironment environment = QProcessEnvironment::systemEnvironment();
    const QString runtimeDir = qEnvironmentVariable("XDG_RUNTIME_DIR");
    const QString waylandDisplay = qEnvironmentVariable("WAYLAND_DISPLAY");
    const QString waylandSocket = runtimeDir.isEmpty() || waylandDisplay.isEmpty()
        ? QString() : QDir(runtimeDir).filePath(waylandDisplay);
    if (!waylandSocket.isEmpty() && QFileInfo::exists(waylandSocket)) {
        environment.insert(QStringLiteral("XDG_RUNTIME_DIR"), runtimeDir);
        environment.insert(QStringLiteral("WAYLAND_DISPLAY"), waylandDisplay);
        environment.insert(QStringLiteral("XDG_SESSION_TYPE"), QStringLiteral("wayland"));
        environment.insert(QStringLiteral("XDG_CURRENT_DESKTOP"), QStringLiteral("LunaOS"));
        environment.insert(QStringLiteral("QT_QPA_PLATFORM"), QStringLiteral("wayland"));
        environment.insert(QStringLiteral("GDK_BACKEND"), QStringLiteral("wayland,x11"));
        environment.insert(QStringLiteral("MOZ_ENABLE_WAYLAND"), QStringLiteral("1"));
        environment.insert(QStringLiteral("SDL_VIDEODRIVER"), QStringLiteral("wayland"));
    }
    process.setProcessEnvironment(environment);

    qint64 pid = 0;
    const bool ok = process.startDetached(&pid);
    setLaunchMessage(ok
        ? QStringLiteral("Launched %1 (pid %2)").arg(QFileInfo(resolved).fileName()).arg(pid)
        : QStringLiteral("Failed to launch %1").arg(program));
    return ok;
}

void AppStoreService::installFlatpak(const QString &appId)
{
    if (!isValidFlatpakId(appId)) {
        appendLog(QStringLiteral("Refused invalid Flatpak app ID: ") + appId);
        return;
    }
    if (!m_flatpakAvailable) {
        appendLog(QStringLiteral("flatpak is not installed. Install flatpak and enable Flathub first (see Runtimes & APT)."));
        return;
    }
    startFlatpakOp(
        QStringLiteral("Installing %1…").arg(appId),
        { QStringLiteral("install"), QStringLiteral("--user"), QStringLiteral("--noninteractive"), QStringLiteral("-y"), QStringLiteral("flathub"), appId });
}

void AppStoreService::uninstallFlatpak(const QString &appId)
{
    if (!isValidFlatpakId(appId)) {
        appendLog(QStringLiteral("Refused invalid Flatpak app ID: ") + appId);
        return;
    }
    if (!m_flatpakAvailable) {
        appendLog(QStringLiteral("flatpak is not installed."));
        return;
    }
    startFlatpakOp(
        QStringLiteral("Removing %1…").arg(appId),
        { QStringLiteral("uninstall"), QStringLiteral("--user"), QStringLiteral("--noninteractive"), QStringLiteral("-y"), appId });
}

void AppStoreService::updateFlatpak()
{
    if (!m_flatpakAvailable) {
        appendLog(QStringLiteral("flatpak is not installed."));
        return;
    }
    startFlatpakOp(
        QStringLiteral("Updating Flatpak apps…"),
        { QStringLiteral("update"), QStringLiteral("--user"), QStringLiteral("--noninteractive"), QStringLiteral("-y") });
}

void AppStoreService::startFlatpakOp(const QString &label, const QStringList &args)
{
    if (m_busy) {
        appendLog(QStringLiteral("Another package operation is already running."));
        return;
    }

    auto *proc = new QProcess(this);
    m_opProcess = proc;
    m_busy = true;
    m_busyLabel = label;
    appendLog(QStringLiteral("$ flatpak ") + args.join(u' '));
    emit operationChanged();

    connect(proc, &QProcess::readyReadStandardOutput, this, [this, proc] {
        const QString chunk = QString::fromUtf8(proc->readAllStandardOutput()).trimmed();
        if (!chunk.isEmpty()) appendLog(chunk);
    });
    connect(proc, &QProcess::readyReadStandardError, this, [this, proc] {
        const QString chunk = QString::fromUtf8(proc->readAllStandardError()).trimmed();
        if (!chunk.isEmpty()) appendLog(chunk);
    });
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this, [this, proc](int exitCode, QProcess::ExitStatus status) {
        const bool ok = (status == QProcess::NormalExit && exitCode == 0);
        appendLog(ok
            ? QStringLiteral("Completed successfully.")
            : QStringLiteral("Exited with error code %1.").arg(exitCode));
        m_busy = false;
        m_busyLabel.clear();
        m_opProcess = nullptr;
        proc->deleteLater();
        emit operationChanged();
        refreshInstalled();
    });
    connect(proc, &QProcess::errorOccurred, this, [this, proc](QProcess::ProcessError) {
        appendLog(QStringLiteral("Process error: ") + proc->errorString());
        m_busy = false;
        m_busyLabel.clear();
        m_opProcess = nullptr;
        proc->deleteLater();
        emit operationChanged();
    });

    proc->start(QStringLiteral("flatpak"), args);
}

void AppStoreService::cancelOperation()
{
    if (m_opProcess && m_opProcess->state() != QProcess::NotRunning) {
        m_opProcess->terminate();
        appendLog(QStringLiteral("Cancellation requested."));
    }
}

void AppStoreService::clearLog()
{
    m_operationLog.clear();
    emit operationChanged();
}

void AppStoreService::searchApt(const QString &query)
{
    const QString q = query.trimmed().left(80);
    if (q.size() < 2) {
        m_aptResults.clear();
        m_aptStatus = QStringLiteral("Enter at least 2 characters to search apt-cache.");
        emit aptChanged();
        return;
    }
    if (!m_aptAvailable) {
        m_aptResults.clear();
        m_aptStatus = QStringLiteral("apt-cache is not available on this host.");
        emit aptChanged();
        return;
    }

    if (m_aptProcess) {
        m_aptProcess->kill();
        m_aptProcess->deleteLater();
        m_aptProcess = nullptr;
    }

    auto *proc = new QProcess(this);
    m_aptProcess = proc;
    m_aptSearching = true;
    m_aptStatus = QStringLiteral("Searching Ubuntu / Debian index…");
    emit aptChanged();

    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this, [this, proc, q](int exitCode, QProcess::ExitStatus) {
        if (m_aptProcess != proc) {
            proc->deleteLater();
            return;
        }
        m_aptProcess = nullptr;
        m_aptSearching = false;
        m_aptResults.clear();

        if (exitCode != 0) {
            m_aptStatus = QStringLiteral("apt-cache exited with code %1.").arg(exitCode);
            proc->deleteLater();
            emit aptChanged();
            return;
        }

        const QList<QByteArray> lines = proc->readAllStandardOutput().split('\n');
        proc->deleteLater();

        for (const QByteArray &raw : lines) {
            const QString line = QString::fromUtf8(raw).trimmed();
            if (line.isEmpty()) continue;
            const int sep = line.indexOf(QStringLiteral(" - "));
            const QString pkg = sep > 0 ? line.left(sep).trimmed() : line;
            const QString desc = sep > 0 ? line.mid(sep + 3).trimmed() : QString();
            m_aptResults.append(QVariantMap{
                { QStringLiteral("name"), pkg },
                { QStringLiteral("summary"), desc },
                { QStringLiteral("hint"), QStringLiteral("luna-pkg ubuntu-exec sudo apt install ") + pkg },
            });
            if (m_aptResults.size() >= kMaxAptResults) break;
        }

        m_aptStatus = m_aptResults.isEmpty()
            ? QStringLiteral("No APT packages matched \"%1\".").arg(q)
            : QStringLiteral("Showing %1 package(s)").arg(m_aptResults.size());
        emit aptChanged();
    });

    connect(proc, &QProcess::errorOccurred, this, [this, proc](QProcess::ProcessError) {
        if (m_aptProcess != proc) {
            proc->deleteLater();
            return;
        }
        m_aptProcess = nullptr;
        m_aptSearching = false;
        m_aptStatus = QStringLiteral("Failed to start apt-cache: ") + proc->errorString();
        proc->deleteLater();
        emit aptChanged();
    });

    proc->start(QStringLiteral("apt-cache"), { QStringLiteral("search"), QStringLiteral("--"), q });
}

bool AppStoreService::launchAppImage(const QString &path)
{
    const QString trimmed = path.trimmed();
    if (trimmed.isEmpty()) {
        setLaunchMessage(QStringLiteral("Enter a path to a local .AppImage file."));
        return false;
    }
    if (!m_bwrapAvailable) {
        setLaunchMessage(QStringLiteral("Refused unsandboxed launch: Bubblewrap (bwrap) is not installed."));
        return false;
    }

    const QFileInfo fi(trimmed);
    const QString canonical = fi.canonicalFilePath();
    if (canonical.isEmpty() || !fi.exists() || !fi.isFile()) {
        setLaunchMessage(QStringLiteral("AppImage file not found: %1").arg(trimmed));
        return false;
    }
    if (!canonical.endsWith(QStringLiteral(".AppImage"), Qt::CaseInsensitive) && !fi.isExecutable()) {
        setLaunchMessage(QStringLiteral("File must be an executable or .AppImage bundle."));
        return false;
    }

    const QString sandboxHome = QDir::homePath()
        + QStringLiteral("/.local/share/lunaos/appimage-home/")
        + sanitizeSandboxName(fi.completeBaseName());
    QDir().mkpath(sandboxHome);

    QStringList args{
        QStringLiteral("--ro-bind"), QStringLiteral("/usr"), QStringLiteral("/usr"),
        QStringLiteral("--ro-bind"), QStringLiteral("/lib"), QStringLiteral("/lib"),
        QStringLiteral("--ro-bind-try"), QStringLiteral("/lib64"), QStringLiteral("/lib64"),
        QStringLiteral("--ro-bind"), QStringLiteral("/bin"), QStringLiteral("/bin"),
        QStringLiteral("--ro-bind-try"), QStringLiteral("/etc"), QStringLiteral("/etc"),
        QStringLiteral("--dev"), QStringLiteral("/dev"),
        QStringLiteral("--proc"), QStringLiteral("/proc"),
        QStringLiteral("--tmpfs"), QStringLiteral("/tmp"),
        QStringLiteral("--bind"), sandboxHome, QStringLiteral("/home/app"),
        QStringLiteral("--ro-bind"), canonical, QStringLiteral("/run/lunaos-app.AppImage"),
        QStringLiteral("--unshare-pid"),
        QStringLiteral("--unshare-ipc"),
        QStringLiteral("--die-with-parent"),
        QStringLiteral("--setenv"), QStringLiteral("HOME"), QStringLiteral("/home/app"),
        QStringLiteral("--setenv"), QStringLiteral("APPIMAGE_EXTRACT_AND_RUN"), QStringLiteral("1"),
    };

    const QString runtimeDir = qEnvironmentVariable("XDG_RUNTIME_DIR");
    const QString waylandDisplay = qEnvironmentVariable("WAYLAND_DISPLAY");
    if (!runtimeDir.isEmpty() && !waylandDisplay.isEmpty()) {
        const QString sock = runtimeDir + u'/' + waylandDisplay;
        if (QFileInfo::exists(sock)) {
            args << QStringLiteral("--bind") << sock << sock
                 << QStringLiteral("--setenv") << QStringLiteral("XDG_RUNTIME_DIR") << runtimeDir
                 << QStringLiteral("--setenv") << QStringLiteral("WAYLAND_DISPLAY") << waylandDisplay;
        }
    }
    const QString display = qEnvironmentVariable("DISPLAY");
    if (!display.isEmpty() && QFileInfo::exists(QStringLiteral("/tmp/.X11-unix"))) {
        args << QStringLiteral("--ro-bind") << QStringLiteral("/tmp/.X11-unix") << QStringLiteral("/tmp/.X11-unix")
             << QStringLiteral("--setenv") << QStringLiteral("DISPLAY") << display;
    }

    args << QStringLiteral("/run/lunaos-app.AppImage");

    qint64 pid = 0;
    const bool ok = QProcess::startDetached(QStringLiteral("bwrap"), args, sandboxHome, &pid);
    setLaunchMessage(ok
        ? QStringLiteral("Launched sandboxed %1 (pid %2)").arg(fi.fileName()).arg(pid)
        : QStringLiteral("Failed to launch Bubblewrap sandbox for %1").arg(fi.fileName()));
    return ok;
}

void AppStoreService::appendLog(const QString &text)
{
    if (!m_operationLog.isEmpty()) m_operationLog.append(u'\n');
    m_operationLog.append(text);
    if (m_operationLog.size() > kMaxLogChars) {
        m_operationLog = m_operationLog.right(kMaxLogChars - 2000);
    }
    emit operationChanged();
}

void AppStoreService::setLaunchMessage(const QString &msg)
{
    if (m_lastLaunchMessage == msg) return;
    m_lastLaunchMessage = msg;
    emit launchMessageChanged();
}
