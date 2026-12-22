// LunaOS App Compatibility & Hardware Driver Discovery Service
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QVariantList>

class AppCompatService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList runtimes READ runtimes CONSTANT)
    Q_PROPERTY(QVariantList drivers READ drivers CONSTANT)
    Q_PROPERTY(QString kernelVersion READ kernelVersion CONSTANT)
    Q_PROPERTY(QString osName READ osName CONSTANT)
    Q_PROPERTY(QString cpuArch READ cpuArch CONSTANT)

public:
    explicit AppCompatService(QObject *parent = nullptr);

    QVariantList runtimes() const { return m_runtimes; }
    QVariantList drivers() const { return m_drivers; }
    QString kernelVersion() const { return m_kernelVersion; }
    QString osName() const;
    QString cpuArch() const;

    Q_INVOKABLE QString installHint(const QString &ecosystem) const;

private:
    QVariantList m_runtimes;
    QVariantList m_drivers;
    QString m_kernelVersion;
};
