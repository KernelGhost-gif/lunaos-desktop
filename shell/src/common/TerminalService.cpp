// LunaOS Interactive Terminal Command Service
// SPDX-License-Identifier: GPL-3.0-only

#include "TerminalService.h"

#include <QDateTime>
#include <QDir>
#include <QProcess>
#include <QStandardPaths>
#include <QSysInfo>

TerminalService::TerminalService(QObject *parent)
    : QObject(parent)
    , m_cwd(QDir::homePath())
{
    appendLine(QStringLiteral("LunaOS Terminal — type 'help' for commands."));
}

void TerminalService::clear()
{
    m_output.clear();
    emit outputChanged();
}

void TerminalService::appendLine(const QString &line)
{
    if (!m_output.isEmpty()) {
        m_output.append(u'\n');
    }
    m_output.append(line);
    if (m_output.size() > 16000) {
        m_output = m_output.right(12000);
    }
    emit outputChanged();
}

void TerminalService::runCommand(const QString &rawCommand)
{
    const QString cmd = rawCommand.trimmed();
    appendLine(QStringLiteral("~ % ") + cmd);
    if (cmd.isEmpty()) return;

    if (cmd == QStringLiteral("clear")) {
        clear();
        return;
    }
    if (cmd == QStringLiteral("help")) {
        appendLine(QStringLiteral("Built-ins: help, pwd, ls, cd <dir>, date, uname, whoami, echo <text>, clear, apps, drivers"));
        return;
    }
    if (cmd == QStringLiteral("pwd")) {
        appendLine(m_cwd);
        return;
    }
    if (cmd == QStringLiteral("date")) {
        appendLine(QDateTime::currentDateTime().toString(QStringLiteral("ddd d MMM yyyy HH:mm:ss")));
        return;
    }
    if (cmd == QStringLiteral("whoami")) {
        appendLine(qEnvironmentVariable("USER", QStringLiteral("luna")));
        return;
    }
    if (cmd == QStringLiteral("uname") || cmd == QStringLiteral("uname -a")) {
        appendLine(QSysInfo::prettyProductName() + QStringLiteral(" ") + QSysInfo::kernelVersion() + QStringLiteral(" ") + QSysInfo::currentCpuArchitecture());
        return;
    }
    if (cmd.startsWith(QStringLiteral("echo "))) {
        appendLine(cmd.mid(5));
        return;
    }
    if (cmd == QStringLiteral("ls")) {
        const QStringList list = QDir(m_cwd).entryList(QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot, QDir::DirsFirst | QDir::Name);
        appendLine(list.isEmpty() ? QStringLiteral("(empty)") : list.join(QStringLiteral("  ")));
        return;
    }
    if (cmd.startsWith(QStringLiteral("cd "))) {
        const QString target = cmd.mid(3).trimmed();
        QDir dir(m_cwd);
        if (dir.cd(target)) {
            m_cwd = dir.absolutePath();
            emit cwdChanged();
        } else {
            appendLine(QStringLiteral("cd: no such directory: ") + target);
        }
        return;
    }
    if (cmd == QStringLiteral("apps")) {
        for (const QString &tool : { QStringLiteral("sway"), QStringLiteral("flatpak"), QStringLiteral("distrobox"), QStringLiteral("podman"), QStringLiteral("apt"), QStringLiteral("Xwayland") }) {
            const QString found = QStandardPaths::findExecutable(tool);
            appendLine(QStringLiteral("  %1: %2").arg(tool, found.isEmpty() ? QStringLiteral("not installed") : found));
        }
        return;
    }
    if (cmd == QStringLiteral("drivers")) {
        for (const QString &cls : { QStringLiteral("drm"), QStringLiteral("net"), QStringLiteral("sound"), QStringLiteral("power_supply") }) {
            const QDir d(QStringLiteral("/sys/class/") + cls);
            const QStringList items = d.exists() ? d.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System) : QStringList{};
            appendLine(QStringLiteral("  %1: %2").arg(cls, items.isEmpty() ? QStringLiteral("none") : items.join(QStringLiteral(", "))));
        }
        return;
    }

    // Run standard non-shell executable directly (no implicit shell expansion).
    const QStringList parts = QProcess::splitCommand(cmd);
    if (parts.isEmpty()) return;
    const QString exe = QStandardPaths::findExecutable(parts.first());
    if (exe.isEmpty()) {
        appendLine(QStringLiteral("command not found: ") + parts.first());
        return;
    }
    QProcess proc;
    proc.setWorkingDirectory(m_cwd);
    proc.start(exe, parts.mid(1));
    if (!proc.waitForFinished(3000)) {
        proc.kill();
        appendLine(QStringLiteral("command timed out"));
        return;
    }
    const QString out = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
    const QString err = QString::fromUtf8(proc.readAllStandardError()).trimmed();
    if (!out.isEmpty()) appendLine(out);
    if (!err.isEmpty()) appendLine(err);
}
