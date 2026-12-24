// LunaOS Desktop Shell — Qt 6 Wayland Compositor Entrypoint
// SPDX-License-Identifier: GPL-3.0-only

#include <QCommandLineParser>
#include <QProcess>
#include <QDir>
#include <QFile>
#include <QFileDevice>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTimer>
#include <QUrl>
#include <QtQuick/QQuickWindow>

#include <unistd.h>

#include "common/AccountService.h"
#include "common/AppCompatService.h"
#include "common/AppStoreService.h"
#include "common/ClipboardService.h"
#include "common/FilesService.h"
#include "common/IconProvider.h"
#include "common/LunaState.h"
#include "common/PermissionBrokerModel.h"
#include "common/SystemStatsService.h"
#include "common/TasksService.h"
#include "common/TerminalService.h"
#include "common/WindowModel.h"

int main(int argc, char **argv)
{
    QGuiApplication::setAttribute(Qt::AA_ShareOpenGLContexts);
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("LunaOS"));
    app.setOrganizationName(QStringLiteral("LunaOS"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("LunaOS unprivileged Wayland desktop shell"));
    parser.addHelpOption();
    parser.addVersionOption();

    const QCommandLineOption socketOption(
        QStringLiteral("socket-name"),
        QStringLiteral("Wayland compositor socket name."),
        QStringLiteral("name"),
        QStringLiteral("lunaos-0"));
    const QCommandLineOption screenshotOption(
        QStringLiteral("screenshot"),
        QStringLiteral("Render desktop, save a PNG screenshot, and exit."),
        QStringLiteral("path"));
    const QCommandLineOption screenshotDelayOption(
        QStringLiteral("screenshot-delay"),
        QStringLiteral("Delay before capturing screenshot in milliseconds."),
        QStringLiteral("ms"),
        QStringLiteral("2400"));
    const QCommandLineOption previewDesktopOption(
        QStringLiteral("preview-desktop"),
        QStringLiteral("Bypass lock screen for desktop visual QA."));
    const QCommandLineOption previewWindowsOption(
        QStringLiteral("preview-windows"),
        QStringLiteral("Open Settings/About preview windows for visual QA."));
    const QCommandLineOption previewCcOption(
        QStringLiteral("preview-cc"),
        QStringLiteral("Open Control Center popover for visual QA."));
    const QCommandLineOption previewSpotlightOption(
        QStringLiteral("preview-spotlight"),
        QStringLiteral("Open Spotlight search overlay for visual QA."));
    const QCommandLineOption previewAppsOption(
        QStringLiteral("preview-apps"),
        QStringLiteral("Open App Store window for visual QA."));
    const QCommandLineOption previewAppOption(
        QStringLiteral("preview-app"),
        QStringLiteral("Open one named internal app for visual QA."),
        QStringLiteral("app-id"));
    const QCommandLineOption waylandClientSmokeOption(
        QStringLiteral("wayland-client-smoke"),
        QStringLiteral("Launch foot and verify an external Wayland toplevel connects."));
    const QCommandLineOption previewDockOption(
        QStringLiteral("preview-dock"),
        QStringLiteral("Use the bottom-dock desktop layout for visual QA."));
    const QCommandLineOption previewLoginOption(
        QStringLiteral("preview-login"),
        QStringLiteral("Show the secure login/setup screen for visual QA."));
    const QCommandLineOption previewWallpaperOption(
        QStringLiteral("wallpaper"),
        QStringLiteral("Initial wallpaper index (0-6)."),
        QStringLiteral("index"),
        QStringLiteral("0"));
    const QCommandLineOption previewPaletteOption(
        QStringLiteral("palette"),
        QStringLiteral("Initial mineral glass palette index (0-4)."),
        QStringLiteral("index"),
        QStringLiteral("0"));
    const QCommandLineOption hideWidgetsOption(
        QStringLiteral("hide-widgets"),
        QStringLiteral("Hide desktop widgets for clean minimal preview."));

    parser.addOption(socketOption);
    parser.addOption(screenshotOption);
    parser.addOption(screenshotDelayOption);
    parser.addOption(previewDesktopOption);
    parser.addOption(previewWindowsOption);
    parser.addOption(previewCcOption);
    parser.addOption(previewSpotlightOption);
    parser.addOption(previewAppsOption);
    parser.addOption(previewAppOption);
    parser.addOption(waylandClientSmokeOption);
    parser.addOption(previewDockOption);
    parser.addOption(previewLoginOption);
    parser.addOption(previewWallpaperOption);
    parser.addOption(previewPaletteOption);
    parser.addOption(hideWidgetsOption);
    parser.process(app);

    // Publish the compositor socket to child applications. Without these values,
    // launched .desktop entries default to wayland-0 and cannot reach lunaos-0.
    QString runtimeDir = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (runtimeDir.isEmpty()) {
        runtimeDir = QDir(QDir::tempPath()).filePath(QStringLiteral("runtime-%1").arg(::getuid()));
        QDir().mkpath(runtimeDir);
        QFile::setPermissions(runtimeDir, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
        qputenv("XDG_RUNTIME_DIR", runtimeDir.toLocal8Bit());
    }
    qputenv("WAYLAND_DISPLAY", parser.value(socketOption).toLocal8Bit());
    qputenv("XDG_SESSION_TYPE", "wayland");
    qputenv("XDG_CURRENT_DESKTOP", "LunaOS");

    LunaState luna;
    luna.setWallpaperIndex(parser.value(previewWallpaperOption).toInt());
    luna.setAccentIndex(parser.value(previewPaletteOption).toInt());
    if (parser.isSet(previewDockOption)) {
        luna.setUseLeftRail(false);
    }

    AccountService accounts;
    const bool showLogin = parser.isSet(previewLoginOption);
    const bool anyDesktopPreview = parser.isSet(previewDesktopOption)
        || parser.isSet(previewWindowsOption)
        || parser.isSet(previewCcOption)
        || parser.isSet(previewSpotlightOption)
        || parser.isSet(previewAppsOption)
        || parser.isSet(previewAppOption);
    if (!showLogin && anyDesktopPreview) {
        accounts.setPreviewBypass(true);
    }

    SystemStatsService sysStats;
    TasksService tasksService;
    ClipboardService clipboardService;
    PermissionBrokerModel broker;
    FilesService filesService;
    TerminalService terminalService;
    AppCompatService appCompat;
    AppStoreService appStore;
    WindowModel windows;

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("lunaos-icons"), new IconProvider());

    engine.rootContext()->setContextProperty(QStringLiteral("luna"), &luna);
    engine.rootContext()->setContextProperty(QStringLiteral("accounts"), &accounts);
    engine.rootContext()->setContextProperty(QStringLiteral("sysStats"), &sysStats);
    engine.rootContext()->setContextProperty(QStringLiteral("tasksService"), &tasksService);
    engine.rootContext()->setContextProperty(QStringLiteral("clipboardService"), &clipboardService);
    engine.rootContext()->setContextProperty(QStringLiteral("broker"), &broker);
    engine.rootContext()->setContextProperty(QStringLiteral("filesService"), &filesService);
    engine.rootContext()->setContextProperty(QStringLiteral("terminalService"), &terminalService);
    engine.rootContext()->setContextProperty(QStringLiteral("appCompat"), &appCompat);
    engine.rootContext()->setContextProperty(QStringLiteral("appStore"), &appStore);
    engine.rootContext()->setContextProperty(QStringLiteral("windows"), &windows);
    engine.rootContext()->setContextProperty(QStringLiteral("waylandSocketName"), parser.value(socketOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenWindows"), parser.isSet(previewWindowsOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenCc"), parser.isSet(previewCcOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenSpotlight"), parser.isSet(previewSpotlightOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenApps"), parser.isSet(previewAppsOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewAppId"), parser.value(previewAppOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewHideWidgets"), parser.isSet(hideWidgetsOption));

    engine.addImportPath(QStringLiteral("qrc:/qt/qml"));
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/LunaOS/qml/Compositor.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    if (parser.isSet(waylandClientSmokeOption)) {
        QTimer::singleShot(700, &app, [&app] {
            if (!QProcess::startDetached(QStringLiteral("/usr/bin/foot"),
                                         { QStringLiteral("--title"), QStringLiteral("LunaOS Wayland smoke") })) {
                qCritical("Could not launch the foot Wayland smoke client");
                app.exit(2);
            }
        });
        QTimer::singleShot(6000, &app, [&app, &windows] {
            if (windows.rowCount() > 0) {
                qInfo("LunaOS Wayland client smoke: PASS");
                app.exit(0);
            } else {
                qCritical("LunaOS Wayland client did not create a toplevel");
                app.exit(1);
            }
        });
    }

    if (parser.isSet(screenshotOption)) {
        const QString path = parser.value(screenshotOption);
        const int delayMs = qMax(250, parser.value(screenshotDelayOption).toInt());

        QTimer::singleShot(delayMs, &app, [&app, &engine, path] {
            QQuickWindow *window = nullptr;
            for (QObject *root : engine.rootObjects()) {
                window = qobject_cast<QQuickWindow *>(root);
                if (!window) {
                    window = root->findChild<QQuickWindow *>();
                }
                if (window) {
                    break;
                }
            }
            if (window) {
                window->grabWindow().save(path);
            }
            app.quit();
        });
    }

    return app.exec();
}
