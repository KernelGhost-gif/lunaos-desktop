// LunaOS Interactive PTY Terminal Service
// SPDX-License-Identifier: GPL-3.0-only

#include "TerminalService.h"

#include <QDir>
#include <QFile>
#include <QRegularExpression>
#include <QSocketNotifier>

#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <fcntl.h>
#include <pty.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

TerminalService::TerminalService(QObject *parent)
    : QObject(parent)
    , m_cwd(QDir::homePath())
{
    startShell();
}

TerminalService::~TerminalService()
{
    if (m_readNotifier) {
        m_readNotifier->setEnabled(false);
    }
    if (m_masterFd >= 0) {
        ::close(m_masterFd);
        m_masterFd = -1;
    }
    if (m_shellPid > 0) {
        ::kill(m_shellPid, SIGHUP);
        int status = 0;
        (void)::waitpid(m_shellPid, &status, WNOHANG);
    }
}

void TerminalService::startShell()
{
    int master = -1;
    const pid_t child = ::forkpty(&master, nullptr, nullptr, nullptr);
    if (child < 0) {
        m_output = QStringLiteral("Unable to start terminal (forkpty failed).");
        emit outputChanged();
        return;
    }

    if (child == 0) {
        const QByteArray home = QFile::encodeName(m_cwd);
        if (::chdir(home.constData()) != 0) {
            _exit(126);
        }
        (void)::setenv("TERM", "xterm-256color", 1);
        (void)::setenv("SHELL", "/bin/bash", 1);
        ::execl("/bin/bash", "bash", "--noprofile", "--norc", "-i", static_cast<char *>(nullptr));
        ::execl("/bin/sh", "sh", "-i", static_cast<char *>(nullptr));
        _exit(127);
    }

    m_shellPid = child;
    m_masterFd = master;
    const int flags = ::fcntl(m_masterFd, F_GETFL, 0);
    if (flags >= 0) {
        (void)::fcntl(m_masterFd, F_SETFL, flags | O_NONBLOCK);
    }

    m_readNotifier = new QSocketNotifier(m_masterFd, QSocketNotifier::Read, this);
    connect(m_readNotifier, &QSocketNotifier::activated, this, [this] {
        readAvailable();
    });

    m_output = QStringLiteral("LunaOS Terminal — interactive shell\n");
    emit outputChanged();
}

void TerminalService::sendInput(const QString &text)
{
    if (m_masterFd < 0 || text.isEmpty()) {
        return;
    }
    const QByteArray bytes = text.toLocal8Bit();
    const char *cursor = bytes.constData();
    qsizetype remaining = bytes.size();
    while (remaining > 0) {
        const ssize_t written = ::write(m_masterFd, cursor, static_cast<size_t>(remaining));
        if (written > 0) {
            cursor += written;
            remaining -= written;
            continue;
        }
        if (written < 0 && errno == EINTR) {
            continue;
        }
        break;
    }
}

void TerminalService::sendControl(int controlCode)
{
    if (controlCode < 0 || controlCode > 31 || m_masterFd < 0) {
        return;
    }
    const char value = static_cast<char>(controlCode);
    ssize_t written;
    do {
        written = ::write(m_masterFd, &value, 1);
    } while (written < 0 && errno == EINTR);
    if (written != 1) {
        return;
    }
}

void TerminalService::clear()
{
    m_output.clear();
    emit outputChanged();
}

void TerminalService::readAvailable()
{
    if (m_masterFd < 0) {
        return;
    }

    char buffer[8192];
    bool received = false;
    for (;;) {
        const ssize_t count = ::read(m_masterFd, buffer, sizeof(buffer));
        if (count > 0) {
            appendTerminalData(QByteArray(buffer, static_cast<qsizetype>(count)));
            received = true;
            continue;
        }
        if (count < 0 && errno == EINTR) {
            continue;
        }
        if (count < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            break;
        }
        if (count == 0 || (count < 0 && errno == EIO)) {
            if (m_readNotifier) {
                m_readNotifier->setEnabled(false);
            }
            break;
        }
        break;
    }

    if (received) {
        updateInputEchoMode();
    }
}

void TerminalService::appendTerminalData(const QByteArray &data)
{
    QString chunk = QString::fromLocal8Bit(data);
    chunk.remove(QRegularExpression(QStringLiteral("\\x1B\\[[0-?]*[ -/]*[@-~]")));
    chunk.remove(QRegularExpression(QStringLiteral("\\x1B\\][^\\x07]*(?:\\x07|\\x1B\\\\)")));
    chunk.remove(QChar('\r'));
    chunk.remove(QChar('\b'));
    if (chunk.isEmpty()) {
        return;
    }

    m_output.append(chunk);
    if (m_output.size() > 50000) {
        m_output = m_output.right(40000);
    }
    emit outputChanged();
}

void TerminalService::updateInputEchoMode()
{
    if (m_masterFd < 0) {
        return;
    }
    struct termios attributes {};
    if (::tcgetattr(m_masterFd, &attributes) != 0) {
        return;
    }
    const bool next = (attributes.c_lflag & ECHO) != 0;
    if (next != m_inputEchoEnabled) {
        m_inputEchoEnabled = next;
        emit inputEchoChanged();
    }
}
