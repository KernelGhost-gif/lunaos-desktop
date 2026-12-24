// LunaOS Interactive PTY Terminal Service
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QByteArray>
#include <QObject>
#include <QString>
#include <sys/types.h>

class QSocketNotifier;

class TerminalService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString output READ output NOTIFY outputChanged)
    Q_PROPERTY(QString cwd READ cwd NOTIFY cwdChanged)
    Q_PROPERTY(bool inputEchoEnabled READ inputEchoEnabled NOTIFY inputEchoChanged)

public:
    explicit TerminalService(QObject *parent = nullptr);
    ~TerminalService() override;

    QString output() const { return m_output; }
    QString cwd() const { return m_cwd; }
    bool inputEchoEnabled() const { return m_inputEchoEnabled; }

    Q_INVOKABLE void sendInput(const QString &text);
    Q_INVOKABLE void sendControl(int controlCode);
    Q_INVOKABLE void clear();

signals:
    void outputChanged();
    void cwdChanged();
    void inputEchoChanged();

private:
    void startShell();
    void readAvailable();
    void appendTerminalData(const QByteArray &data);
    void updateInputEchoMode();

    QString m_cwd;
    QString m_output;
    pid_t m_shellPid = -1;
    int m_masterFd = -1;
    QSocketNotifier *m_readNotifier = nullptr;
    bool m_inputEchoEnabled = true;
};
