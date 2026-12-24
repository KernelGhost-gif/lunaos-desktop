// PTY terminal input/output smoke test
// SPDX-License-Identifier: GPL-3.0-only

#include "common/TerminalService.h"

#include <QCoreApplication>
#include <QTextStream>
#include <QTimer>

#include <cstdio>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    TerminalService terminal;
    const QString marker = QStringLiteral("LUNAOS_PTY_SMOKE_OK");
    bool observedNoEcho = false;

    QObject::connect(&terminal, &TerminalService::inputEchoChanged, &app, [&] {
        if (!terminal.inputEchoEnabled()) {
            observedNoEcho = true;
        }
    });

    QObject::connect(&terminal, &TerminalService::outputChanged, &app, [&] {
        if (observedNoEcho && terminal.output().contains(marker)) {
            app.exit(0);
        }
    });

    // Disable echo first so the marker cannot be satisfied by the input line
    // being echoed back by the PTY.
    QTimer::singleShot(400, &app, [&] {
        terminal.sendInput(QStringLiteral("stty -echo\n"));
    });
    QTimer::singleShot(700, &app, [&] {
        terminal.sendInput(QStringLiteral("printf 'LUNAOS_PTY_SMOKE_OK\\n'\n"));
    });
    QTimer::singleShot(7000, &app, [&] {
        if (!observedNoEcho || !terminal.output().contains(marker)) {
            QTextStream error(stderr);
            error << "PTY smoke test failed. echo-disabled=" << observedNoEcho
                  << "\nTerminal output:\n" << terminal.output() << Qt::endl;
            app.exit(1);
        }
    });

    return app.exec();
}
