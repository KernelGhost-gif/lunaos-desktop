// LunaOS App Compatibility & Hardware Driver Discovery Service
// SPDX-License-Identifier: GPL-3.0-only

#include "AppCompatService.h"

#include <QDir>
#include <QStandardPaths>
#include <QSysInfo>
#include <QVariantMap>

AppCompatService::AppCompatService(QObject *parent)
    : QObject(parent)
    , m_kernelVersion(QSysInfo::kernelVersion())
{
    auto probe = [](const QString &name, const QString &desc, const QString &bin, const QString &kind) {
        const bool present = !bin.isEmpty() && !QStandardPaths::findExecutable(bin).isEmpty();
        return QVariantMap{
            { "name", name },
            { "desc", desc },
            { "bin", bin },
            { "kind", kind },
            { "available", present },
        };
    };

    m_runtimes = {
        QVariantMap{ { "name", "Native LunaOS" }, { "desc", "Signed desktop apps with built-in isolation" },
                     { "bin", "luna-pkg" }, { "kind", "native" }, { "available", true } },
        probe(QStringLiteral("Flatpak"), QStringLiteral("Flathub desktop apps via XDG portals"), QStringLiteral("flatpak"), QStringLiteral("flatpak")),
        probe(QStringLiteral("Ubuntu (.deb / apt)"), QStringLiteral("Isolated Ubuntu container runtime"), QStringLiteral("distrobox"), QStringLiteral("ubuntu")),
        probe(QStringLiteral("Debian (.deb / apt)"), QStringLiteral("Isolated Debian container runtime"), QStringLiteral("podman"), QStringLiteral("debian")),
        probe(QStringLiteral("AppImage"), QStringLiteral("Portable Linux bundles in a sandbox"), QStringLiteral("bwrap"), QStringLiteral("appimage")),
        probe(QStringLiteral("Legacy X11"), QStringLiteral("Per-app isolated Xwayland bridge"), QStringLiteral("Xwayland"), QStringLiteral("x11")),
    };

    auto scanClass = [](const QString &title, const QString &cls, const QString &fallback) {
        const QDir dir(QStringLiteral("/sys/class/") + cls);
        const QStringList items = dir.exists() ? dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System) : QStringList{};
        return QVariantMap{
            { "category", title },
            { "devices", items.isEmpty() ? fallback : items.join(QStringLiteral(", ")) },
            { "detected", !items.isEmpty() },
        };
    };

    m_drivers = {
        scanClass(QStringLiteral("Graphics (DRM/KMS)"), QStringLiteral("drm"), QStringLiteral("Intel, AMD, Nouveau, VirtIO, SimpleDRM")),
        scanClass(QStringLiteral("Network & Wi-Fi"), QStringLiteral("net"), QStringLiteral("Intel, Realtek, Qualcomm, MediaTek")),
        scanClass(QStringLiteral("Audio (ALSA/SOF)"), QStringLiteral("sound"), QStringLiteral("HDA Intel, Realtek, HDMI, USB Audio")),
        scanClass(QStringLiteral("Power & Battery"), QStringLiteral("power_supply"), QStringLiteral("ACPI AC / Battery")),
    };
}

QString AppCompatService::installHint(const QString &ecosystem) const
{
    if (ecosystem == QStringLiteral("flatpak")) return QStringLiteral("luna-pkg install-flatpak <app-id>");
    if (ecosystem == QStringLiteral("ubuntu")) return QStringLiteral("luna-pkg ubuntu-exec <command>");
    if (ecosystem == QStringLiteral("debian")) return QStringLiteral("luna-pkg debian-exec <command>");
    if (ecosystem == QStringLiteral("appimage")) return QStringLiteral("bwrap --ro-bind / / ./App.AppImage");
    if (ecosystem == QStringLiteral("x11")) return QStringLiteral("Runs inside an isolated Xwayland satellite");
    return QStringLiteral("Installed via signed LunaOS package bundle");
}
