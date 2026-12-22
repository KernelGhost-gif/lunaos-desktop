// LunaOS Real System Telemetry Service (/proc, /sys, QStorageInfo — zero fake values)
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>

class SystemStatsService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(int cpuPercent READ cpuPercent NOTIFY updated)
    Q_PROPERTY(QString ramText READ ramText NOTIFY updated)
    Q_PROPERTY(double ramRatio READ ramRatio NOTIFY updated)
    Q_PROPERTY(int diskPercent READ diskPercent NOTIFY updated)
    Q_PROPERTY(QString diskText READ diskText NOTIFY updated)
    Q_PROPERTY(QString tempText READ tempText NOTIFY updated)
    Q_PROPERTY(double tempRatio READ tempRatio NOTIFY updated)
    Q_PROPERTY(QString uptimeText READ uptimeText NOTIFY updated)
    Q_PROPERTY(QString netStatus READ netStatus NOTIFY updated)
    Q_PROPERTY(QString bluetoothStatus READ bluetoothStatus NOTIFY updated)
    Q_PROPERTY(QString batteryText READ batteryText NOTIFY updated)
    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY updated)
    Q_PROPERTY(bool hasBattery READ hasBattery NOTIFY updated)

public:
    explicit SystemStatsService(QObject *parent = nullptr);

    int cpuPercent() const { return m_cpuPercent; }
    QString ramText() const { return m_ramText; }
    double ramRatio() const { return m_ramRatio; }
    int diskPercent() const { return m_diskPercent; }
    QString diskText() const { return m_diskText; }
    QString tempText() const { return m_tempText; }
    double tempRatio() const { return m_tempRatio; }
    QString uptimeText() const { return m_uptimeText; }
    QString netStatus() const { return m_netStatus; }
    QString bluetoothStatus() const { return m_bluetoothStatus; }
    QString batteryText() const { return m_batteryText; }
    int batteryPercent() const { return m_batteryPercent; }
    bool hasBattery() const { return m_hasBattery; }

signals:
    void updated();

private:
    void sample();

    qulonglong m_prevTotal = 0;
    qulonglong m_prevIdle = 0;
    int m_cpuPercent = 0;
    QString m_ramText = QStringLiteral("—");
    double m_ramRatio = 0.0;
    int m_diskPercent = 0;
    QString m_diskText = QStringLiteral("—");
    QString m_tempText = QStringLiteral("—");
    double m_tempRatio = 0.0;
    QString m_uptimeText = QStringLiteral("—");
    QString m_netStatus = QStringLiteral("Offline");
    QString m_bluetoothStatus = QStringLiteral("None detected");
    QString m_batteryText = QStringLiteral("AC");
    int m_batteryPercent = -1;
    bool m_hasBattery = false;
    QTimer m_timer;
};
