// LunaOS Desktop Shell — Qt 6 Wayland Compositor Entrypoint
// SPDX-License-Identifier: GPL-3.0-only

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTimer>
#include <QUrl>
#include <QtQuick/QQuickWindow>

#include "common/AppCompatService.h"
#include "common/ClipboardService.h"
#include "common/FilesService.h"
#include "common/IconProvider.h"
#include "common/LunaState.h"
#include "common/PermissionBrokerModel.h"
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
    const QCommandLineOption previewWindowsOption(
        QStringLiteral("preview-windows"),
        QStringLiteral("Open compact About LunaOS card for visual QA."));
    const QCommandLineOption previewCcOption(
        QStringLiteral("preview-cc"),
        QStringLiteral("Open Control Center popover for visual QA."));
    const QCommandLineOption previewSpotlightOption(
        QStringLiteral("preview-spotlight"),
        QStringLiteral("Open Spotlight launcher for visual QA."));
    const QCommandLineOption previewWallpaperOption(
        QStringLiteral("wallpaper"),
        QStringLiteral("Initial wallpaper index (0-5)."),
        QStringLiteral("index"),
        QStringLiteral("0"));
    const QCommandLineOption hideWidgetsOption(
        QStringLiteral("hide-widgets"),
        QStringLiteral("Hide desktop widgets for clean minimal preview."));

    parser.addOption(socketOption);
    parser.addOption(screenshotOption);
    parser.addOption(screenshotDelayOption);
    parser.addOption(previewWindowsOption);
    parser.addOption(previewCcOption);
    parser.addOption(previewSpotlightOption);
    parser.addOption(previewWallpaperOption);
    parser.addOption(hideWidgetsOption);
    parser.process(app);

    LunaState luna;
    luna.setWallpaperIndex(parser.value(previewWallpaperOption).toInt());
    PermissionBrokerModel broker;
    FilesService filesService;
    ClipboardService clipboardService;
    TerminalService terminalService;
    AppCompatService appCompat;
    WindowModel windows;

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("lunaos-icons"), new IconProvider());

    engine.rootContext()->setContextProperty(QStringLiteral("luna"), &luna);
    engine.rootContext()->setContextProperty(QStringLiteral("broker"), &broker);
    engine.rootContext()->setContextProperty(QStringLiteral("filesService"), &filesService);
    engine.rootContext()->setContextProperty(QStringLiteral("clipboardService"), &clipboardService);
    engine.rootContext()->setContextProperty(QStringLiteral("terminalService"), &terminalService);
    engine.rootContext()->setContextProperty(QStringLiteral("appCompat"), &appCompat);
    engine.rootContext()->setContextProperty(QStringLiteral("windows"), &windows);
    engine.rootContext()->setContextProperty(QStringLiteral("waylandSocketName"), parser.value(socketOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenWindows"), parser.isSet(previewWindowsOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenCc"), parser.isSet(previewCcOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewOpenSpotlight"), parser.isSet(previewSpotlightOption));
    engine.rootContext()->setContextProperty(QStringLiteral("previewHideWidgets"), parser.isSet(hideWidgetsOption));

    // Compatible with Qt 6.4+ (Ubuntu 24.04) and newer Qt 6 releases.
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/LunaOS/qml/Compositor.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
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
