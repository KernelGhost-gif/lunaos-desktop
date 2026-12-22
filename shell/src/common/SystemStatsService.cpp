// LunaOS Real System Telemetry Service (/proc, /sys, QStorageInfo)
// SPDX-License-Identifier: GPL-3.0-only

#include "SystemStatsService.h"

#include <QDir>
#include <QFile>
#include <QStorageInfo>
#include <QTextStream>
#include <algorithm>

SystemStatsService::SystemStatsService(QObject *parent)
    : QObject(parent)
{
    sample();
    m_timer.setInterval(2500);
    connect(&m_timer, &QTimer::timeout, this, &SystemStatsService::sample);
    m_timer.start();
}

void SystemStatsService::sample()
{
    // 1. CPU from /proc/stat
    QFile statFile(QStringLiteral("/proc/stat"));
    if (statFile.open(QIODevice::ReadOnly)) {
        const QByteArray line = statFile.readLine();
        const QList<QByteArray> parts = line.simplified().split(' ');
        if (parts.size() >= 5 && parts[0] == "cpu") {
            qulonglong total = 0;
            for (int i = 1; i < parts.size(); ++i) {
                total += parts[i].toULongLong();
            }
            const qulonglong idle = parts[4].toULongLong()
                + (parts.size() > 5 ? parts[5].toULongLong() : 0);
            if (m_prevTotal > 0 && total > m_prevTotal) {
                const qulonglong dTotal = total - m_prevTotal;
                const qulonglong dIdle = idle >= m_prevIdle ? (idle - m_prevIdle) : 0;
                m_cpuPercent = static_cast<int>(std::clamp<qulonglong>(
                    ((dTotal - dIdle) * 100) / dTotal, 0, 100));
            }
            m_prevTotal = total;
            m_prevIdle = idle;
        }
    }

    // 2. RAM from /proc/meminfo (readAll avoids Qt atEnd() quirk on 0-byte /proc files)
    QFile memFile(QStringLiteral("/proc/meminfo"));
    if (memFile.open(QIODevice::ReadOnly)) {
        qulonglong totalKb = 0;
        qulonglong availKb = 0;
        const QList<QByteArray> lines = memFile.readAll().split('\n');
        for (const QByteArray &line : lines) {
            if (line.startsWith("MemTotal:")) {
                totalKb = line.simplified().split(' ').value(1).toULongLong();
            } else if (line.startsWith("MemAvailable:")) {
                availKb = line.simplified().split(' ').value(1).toULongLong();
            }
        }
        if (totalKb > 0) {
            const qulonglong usedKb = availKb <= totalKb ? (totalKb - availKb) : 0;
            const double usedGb = static_cast<double>(usedKb) / (1024.0 * 1024.0);
            const double totalGb = static_cast<double>(totalKb) / (1024.0 * 1024.0);
            m_ramRatio = std::clamp(usedGb / totalGb, 0.0, 1.0);
            m_ramText = QStringLiteral("%1/%2G")
                .arg(usedGb, 0, 'f', 1)
                .arg(totalGb, 0, 'f', 0);
        }
    }

    // 3. Root filesystem disk usage
    const QStorageInfo root = QStorageInfo::root();
    if (root.isValid() && root.bytesTotal() > 0) {
        const qint64 used = root.bytesTotal() - root.bytesAvailable();
        m_diskPercent = static_cast<int>(std::clamp<qint64>((used * 100) / root.bytesTotal(), 0, 100));
        m_diskText = QStringLiteral("%1%").arg(m_diskPercent);
    }

    // 4. Thermal zone temperature (real sensor or "—")
    QString foundTemp = QStringLiteral("—");
    double foundRatio = 0.0;
    QDir thermalDir(QStringLiteral("/sys/class/thermal"));
    if (thermalDir.exists()) {
        for (const QString &entry : thermalDir.entryList({ QStringLiteral("thermal_zone*") }, QDir::Dirs | QDir::System)) {
            QFile tf(thermalDir.filePath(entry + QStringLiteral("/temp")));
            if (tf.open(QIODevice::ReadOnly)) {
                bool ok = false;
                const int milliC = tf.readAll().trimmed().toInt(&ok);
                if (ok && milliC > 0 && milliC < 150000) {
                    const int c = milliC / 1000;
                    foundTemp = QStringLiteral("%1 °C").arg(c);
                    foundRatio = std::clamp(static_cast<double>(c) / 100.0, 0.0, 1.0);
                    break;
                }
            }
        }
    }
    m_tempText = foundTemp;
    m_tempRatio = foundRatio;

    // 5. Uptime from /proc/uptime
    QFile upFile(QStringLiteral("/proc/uptime"));
    if (upFile.open(QIODevice::ReadOnly)) {
        const qulonglong secs = static_cast<qulonglong>(upFile.readAll().simplified().split(' ').value(0).toDouble());
        const qulonglong hours = secs / 3600;
        const qulonglong mins = (secs % 3600) / 60;
        m_uptimeText = hours > 0
            ? QStringLiteral("%1h %2m").arg(hours).arg(mins, 2, 10, QLatin1Char('0'))
            : QStringLiteral("%1m").arg(mins);
    }

    // 6. Active network link state from /sys/class/net/*/operstate
    QString activeNet = QStringLiteral("Offline");
    QDir netDir(QStringLiteral("/sys/class/net"));
    if (netDir.exists()) {
        for (const QString &iface : netDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
            if (iface == QStringLiteral("lo")) continue;
            QFile sf(netDir.filePath(iface + QStringLiteral("/operstate")));
            if (sf.open(QIODevice::ReadOnly)) {
                const QByteArray st = sf.readAll().trimmed();
                if (st == "up") {
                    activeNet = iface;
                    break;
                }
            }
        }
    }
    m_netStatus = activeNet;

    // 6b. Bluetooth adapter detection from /sys/class/bluetooth
    QDir btDir(QStringLiteral("/sys/class/bluetooth"));
    const QStringList btDevs = btDir.exists() ? btDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System) : QStringList{};
    m_bluetoothStatus = btDevs.isEmpty() ? QStringLiteral("None detected") : QStringLiteral("Ready");

    // 7. Battery from /sys/class/power_supply/BAT*
    m_hasBattery = false;
    m_batteryPercent = -1;
    m_batteryText = QStringLiteral("AC");
    QDir pwrDir(QStringLiteral("/sys/class/power_supply"));
    if (pwrDir.exists()) {
        for (const QString &dev : pwrDir.entryList({ QStringLiteral("BAT*") }, QDir::Dirs | QDir::System)) {
            QFile cap(pwrDir.filePath(dev + QStringLiteral("/capacity")));
            if (cap.open(QIODevice::ReadOnly)) {
                bool ok = false;
                const int pct = cap.readAll().trimmed().toInt(&ok);
                if (ok && pct >= 0 && pct <= 100) {
                    m_hasBattery = true;
                    m_batteryPercent = pct;
                    m_batteryText = QStringLiteral("%1%").arg(pct);
                    break;
                }
            }
        }
    }

    emit updated();
}
