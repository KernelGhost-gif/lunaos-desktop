// LunaOS Interactive Terminal Command Service
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QStringList>

class TerminalService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString output READ output NOTIFY outputChanged)
    Q_PROPERTY(QString cwd READ cwd NOTIFY cwdChanged)

public:
    explicit TerminalService(QObject *parent = nullptr);

    QString output() const { return m_output; }
    QString cwd() const { return m_cwd; }

    Q_INVOKABLE void runCommand(const QString &rawCommand);
    Q_INVOKABLE void clear();

signals:
    void outputChanged();
    void cwdChanged();

private:
    void appendLine(const QString &line);

    QString m_cwd;
    QString m_output;
};
