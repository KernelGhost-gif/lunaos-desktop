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
        probe(QStringLiteral("Native LunaOS (luna-pkg)"), QStringLiteral("Signed desktop package helper"), QStringLiteral("luna-pkg"), QStringLiteral("native")),
        probe(QStringLiteral("Flatpak"), QStringLiteral("Flathub desktop apps via XDG portals"), QStringLiteral("flatpak"), QStringLiteral("flatpak")),
        probe(QStringLiteral("Ubuntu / Debian (apt)"), QStringLiteral("Host or container apt package manager"), QStringLiteral("apt-cache"), QStringLiteral("apt")),
        probe(QStringLiteral("Distrobox"), QStringLiteral("Isolated Ubuntu / Debian containers"), QStringLiteral("distrobox"), QStringLiteral("ubuntu")),
        probe(QStringLiteral("Podman"), QStringLiteral("Rootless container runtime"), QStringLiteral("podman"), QStringLiteral("debian")),
        probe(QStringLiteral("AppImage (Bubblewrap)"), QStringLiteral("Portable bundles in a user-namespace sandbox"), QStringLiteral("bwrap"), QStringLiteral("appimage")),
        probe(QStringLiteral("Sway (Tiling Wayland)"), QStringLiteral("wlroots-based tiling Wayland compositor session"), QStringLiteral("sway"), QStringLiteral("sway")),
        probe(QStringLiteral("Legacy X11"), QStringLiteral("Per-app isolated Xwayland bridge"), QStringLiteral("Xwayland"), QStringLiteral("x11")),
    };

    auto scanClass = [](const QString &title, const QString &cls) {
        const QDir dir(QStringLiteral("/sys/class/") + cls);
        const QStringList items = dir.exists() ? dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System) : QStringList{};
        return QVariantMap{
            { "category", title },
            { "devices", items.isEmpty() ? QStringLiteral("None detected") : items.join(QStringLiteral(", ")) },
            { "detected", !items.isEmpty() },
        };
    };

    m_drivers = {
        scanClass(QStringLiteral("Graphics (DRM/KMS)"), QStringLiteral("drm")),
        scanClass(QStringLiteral("Network & Wi-Fi"), QStringLiteral("net")),
        scanClass(QStringLiteral("Bluetooth"), QStringLiteral("bluetooth")),
        scanClass(QStringLiteral("Audio (ALSA/SOF)"), QStringLiteral("sound")),
        scanClass(QStringLiteral("Power & Battery"), QStringLiteral("power_supply")),
        scanClass(QStringLiteral("Backlight"), QStringLiteral("backlight")),
    };
}

QString AppCompatService::osName() const
{
    return QSysInfo::prettyProductName();
}

QString AppCompatService::cpuArch() const
{
    return QSysInfo::currentCpuArchitecture();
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
