// SPDX-License-Identifier: GPL-3.0-only
#include <QCommandLineParser>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QProcessEnvironment>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTimer>

static bool isMounted(const QJsonObject &disk) {
    for (const auto &point : disk.value("mountpoints").toArray())
        if (!point.isNull() && !point.toString().trimmed().isEmpty()) return true;
    for (const auto &child : disk.value("children").toArray())
        if (isMounted(child.toObject())) return true;
    return false;
}

class Installer final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList disks READ disks NOTIFY disksChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(int progress READ progress NOTIFY progressChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool demo READ demo CONSTANT)

public:
    explicit Installer(bool demo, QObject *parent = nullptr)
        : QObject(parent), m_demo(demo), m_process(new QProcess(this)) {
        m_process->setProcessChannelMode(QProcess::MergedChannels);
        connect(m_process, &QProcess::readyRead, this, &Installer::readOutput);
        connect(m_process, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
                this, [this](int code, QProcess::ExitStatus result) {
            if (result == QProcess::NormalExit && code == 0) {
                setProgress(100);
                setStatus("Installation complete. Remove the USB and restart.");
            } else {
                setStatus("Installation failed. Review the installer output and retry.");
            }
            setBusy(false);
        });
        refresh();
    }

    QVariantList disks() const { return m_disks; }
    QString status() const { return m_status; }
    int progress() const { return m_progress; }
    bool busy() const { return m_busy; }
    bool demo() const { return m_demo; }

    Q_INVOKABLE void refresh() {
        QVariantList result;
        if (m_demo) {
            result << QVariantMap{{"device", "/dev/vda"}, {"name", "QEMU Virtual Disk"},
                {"size", "64.0 GB"}, {"detail", "Preview device · no writes"},
                {"mounted", false}, {"eligible", true}};
        } else {
            QProcess probe;
            probe.start("lsblk", {"--json", "--bytes", "-o", "NAME,SIZE,TYPE,MODEL,TRAN,MOUNTPOINTS"});
            if (probe.waitForStarted(3000) && probe.waitForFinished(8000) &&
                probe.exitStatus() == QProcess::NormalExit && probe.exitCode() == 0) {
                const auto entries = QJsonDocument::fromJson(probe.readAllStandardOutput())
                    .object().value("blockdevices").toArray();
                for (const auto &entry : entries) {
                    const auto disk = entry.toObject();
                    if (disk.value("type").toString() != "disk") continue;
                    const QString name = disk.value("name").toString();
                    if (name.isEmpty() || name.startsWith("loop")) continue;
                    const bool mounted = isMounted(disk);
                    const double bytes = disk.value("size").toDouble();
                    const bool small = bytes < 16.0 * 1024 * 1024 * 1024;
                    const QString model = disk.value("model").toString().trimmed();
                    const QString transport = disk.value("tran").toString().toUpper();
                    result << QVariantMap{
                        {"device", "/dev/" + name},
                        {"name", model.isEmpty() ? "System disk" : model},
                        {"size", QString::number(bytes / 1e9, 'f', 1) + " GB"},
                        {"detail", transport.isEmpty() ? "Internal storage" : transport + " storage"},
                        {"mounted", mounted}, {"eligible", !mounted && !small}
                    };
                }
            } else {
                setStatus("Could not read disks. Refresh after the live system starts.");
            }
        }
        m_disks = result;
        emit disksChanged();
    }

    Q_INVOKABLE bool install(const QString &device, const QString &user, const QString &password) {
        if (m_demo) {
            setStatus("Safe preview: disk writes are disabled.");
            return false;
        }
        if (m_busy || m_process->state() != QProcess::NotRunning) return false;

        bool eligible = false;
        for (const auto &entry : m_disks) {
            const auto disk = entry.toMap();
            if (disk.value("device").toString() == device && disk.value("eligible").toBool())
                eligible = true;
        }
        static const QRegularExpression userPattern("^[a-z_][a-z0-9_-]{0,31}$");
        if (!eligible || !userPattern.match(user).hasMatch() || password.size() < 8 ||
            password.contains('\n') || password.contains(':')) {
            setStatus("Choose an available disk and enter a valid account.");
            return false;
        }

        auto env = QProcessEnvironment::systemEnvironment();
        env.insert("LUNAOS_DISK_ERASE_CONFIRM", device);
        m_process->setProcessEnvironment(env);
        m_process->start("sudo", {"-n", "--preserve-env=LUNAOS_DISK_ERASE_CONFIRM",
            "/usr/local/sbin/lunaos-install", device, "lunaos", user, "desktop"});
        if (!m_process->waitForStarted(4000)) {
            setStatus("Could not start the privileged installer: " + m_process->errorString());
            return false;
        }
        m_process->write(password.toUtf8() + '\n');
        m_process->closeWriteChannel();
        setProgress(1);
        setBusy(true);
        setStatus("Preparing your LunaOS installation…");
        return true;
    }

signals:
    void disksChanged();
    void statusChanged();
    void progressChanged();
    void busyChanged();

private:
    void setStatus(const QString &value) {
        if (m_status == value) return;
        m_status = value;
        emit statusChanged();
    }
    void setProgress(int value) {
        const int bounded = qBound(0, value, 100);
        if (m_progress == bounded) return;
        m_progress = bounded;
        emit progressChanged();
    }
    void setBusy(bool value) {
        if (m_busy == value) return;
        m_busy = value;
        emit busyChanged();
    }
    void readOutput() {
        m_pending += QString::fromUtf8(m_process->readAll());
        qsizetype end = -1;
        while ((end = m_pending.indexOf('\n')) >= 0) {
            const QString line = m_pending.left(end).trimmed();
            m_pending.remove(0, end + 1);
            if (!line.startsWith("LUNA_PROGRESS\t")) continue;
            const auto fields = line.split('\t');
            if (fields.size() >= 3) {
                bool ok = false;
                const int percent = fields.at(1).toInt(&ok);
                if (ok) setProgress(percent);
                setStatus(fields.mid(2).join(' '));
            }
        }
    }

    QVariantList m_disks;
    QString m_status = "Ready when you are.";
    QString m_pending;
    int m_progress = 0;
    bool m_busy = false;
    const bool m_demo;
    QProcess *m_process;
};

int main(int argc, char **argv) {
    QQuickStyle::setStyle("Basic");
    QGuiApplication app(argc, argv);
    app.setApplicationName("LunaOS Installer");
    app.setOrganizationName("LunaOS");

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addOption({"demo", "Safe UI preview; disk writes are disabled."});
    parser.addOption({"screenshot", "Save a screenshot and exit.", "path"});
    parser.addOption({"screenshot-delay", "Screenshot delay in milliseconds.", "ms", "1800"});
    parser.process(app);

    Installer installer(parser.isSet("demo"));
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("installer", &installer);
    engine.load(QUrl("qrc:/qt/qml/LunaOSInstaller/Main.qml"));
    if (engine.rootObjects().isEmpty()) return 1;

    if (parser.isSet("screenshot")) {
        const QString path = parser.value("screenshot");
        const int delay = qMax(250, parser.value("screenshot-delay").toInt());
        QTimer::singleShot(delay, &app, [&app, &engine, path] {
            if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first()))
                window->grabWindow().save(path);
            app.quit();
        });
    }
    return app.exec();
}

#include "main.moc"
