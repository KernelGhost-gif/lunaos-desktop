// LunaOS Shell Runtime State & Persisted Customization
// SPDX-License-Identifier: GPL-3.0-only

#include "LunaState.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <algorithm>

LunaState::LunaState(QObject *parent)
    : QObject(parent)
{
    loadConfig();
    updateClock();

    // Read real kernel LSM / SELinux / slot state (never hardcoded strings).
    QFile lsmFile(QStringLiteral("/sys/kernel/security/lsm"));
    if (lsmFile.open(QIODevice::ReadOnly)) {
        const QString lsm = QString::fromUtf8(lsmFile.readAll()).trimmed();
        m_lsmStack = lsm.isEmpty() ? QStringLiteral("Not reported") : lsm;
    } else {
        m_lsmStack = QStringLiteral("Not reported");
    }

    QFile seFile(QStringLiteral("/sys/fs/selinux/enforce"));
    if (seFile.open(QIODevice::ReadOnly)) {
        const QByteArray v = seFile.readAll().trimmed();
        m_kernelPosture = (v == "1") ? QStringLiteral("SELinux enforcing") : QStringLiteral("SELinux permissive");
    } else {
        m_kernelPosture = QStringLiteral("SELinux not active");
    }

    m_activeSlot = QStringLiteral("Single root");
    QFile cmdFile(QStringLiteral("/proc/cmdline"));
    if (cmdFile.open(QIODevice::ReadOnly)) {
        const QList<QByteArray> tokens = cmdFile.readAll().simplified().split(' ');
        for (const QByteArray &tok : tokens) {
            if (tok.startsWith("lunaos.slot=") || tok.startsWith("androidboot.slot_suffix=")) {
                m_activeSlot = QString::fromUtf8(tok.mid(tok.indexOf('=') + 1));
                break;
            }
        }
    }

    // Read real backlight percentage if a backlight device exists.
    QDir blDir(QStringLiteral("/sys/class/backlight"));
    if (blDir.exists()) {
        for (const QString &dev : blDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
            QFile curF(blDir.filePath(dev + QStringLiteral("/brightness")));
            QFile maxF(blDir.filePath(dev + QStringLiteral("/max_brightness")));
            if (curF.open(QIODevice::ReadOnly) && maxF.open(QIODevice::ReadOnly)) {
                bool ok1 = false, ok2 = false;
                const int cur = curF.readAll().trimmed().toInt(&ok1);
                const int mx = maxF.readAll().trimmed().toInt(&ok2);
                if (ok1 && ok2 && mx > 0) {
                    m_brightness = std::clamp((cur * 100) / mx, 0, 100);
                    break;
                }
            }
        }
    }

    m_clockTimer.setInterval(15000);
    connect(&m_clockTimer, &QTimer::timeout, this, &LunaState::updateClock);
    m_clockTimer.start();

    QTimer::singleShot(450, this, [this] {
        m_bootMessage = QStringLiteral("Preparing Wayland session…");
        emit bootMessageChanged();
    });
    QTimer::singleShot(950, this, [this] {
        m_desktopReady = true;
        emit desktopReadyChanged();
    });
}

QString LunaState::configPath() const
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    return (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.config") : base)
        + QStringLiteral("/lunaos/theme.json");
}

void LunaState::loadConfig()
{
    QFile f(configPath());
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) return;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) return;
    const QJsonObject o = doc.object();
    m_darkMode = o.value(QStringLiteral("darkMode")).toBool(m_darkMode);
    m_accentIndex = std::clamp(o.value(QStringLiteral("accentIndex")).toInt(m_accentIndex), 0, 4);
    m_wallpaperIndex = std::clamp(o.value(QStringLiteral("wallpaperIndex")).toInt(m_wallpaperIndex), 0, 6);
    m_glassOpacity = std::clamp(o.value(QStringLiteral("glassOpacity")).toDouble(m_glassOpacity), 0.35, 0.95);
    m_rimGlow = std::clamp(o.value(QStringLiteral("rimGlow")).toDouble(m_rimGlow), 0.15, 1.0);
    m_useLeftRail = o.value(QStringLiteral("useLeftRail")).toBool(m_useLeftRail);
    m_showHeroClock = o.value(QStringLiteral("showHeroClock")).toBool(m_showHeroClock);
    m_showSystemWidget = o.value(QStringLiteral("showSystemWidget")).toBool(m_showSystemWidget);
    m_showTasksWidget = o.value(QStringLiteral("showTasksWidget")).toBool(m_showTasksWidget);
    m_showFilesWidget = o.value(QStringLiteral("showFilesWidget")).toBool(m_showFilesWidget);
    m_showPrivacyWidget = o.value(QStringLiteral("showPrivacyWidget")).toBool(m_showPrivacyWidget);
    m_reducedTransparency = o.value(QStringLiteral("reducedTransparency")).toBool(m_reducedTransparency);
    m_reducedMotion = o.value(QStringLiteral("reducedMotion")).toBool(m_reducedMotion);
}

void LunaState::saveConfig() const
{
    const QString path = configPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    const QJsonObject o{
        { "darkMode", m_darkMode },
        { "accentIndex", m_accentIndex },
        { "wallpaperIndex", m_wallpaperIndex },
        { "glassOpacity", m_glassOpacity },
        { "rimGlow", m_rimGlow },
        { "useLeftRail", m_useLeftRail },
        { "showHeroClock", m_showHeroClock },
        { "showSystemWidget", m_showSystemWidget },
        { "showTasksWidget", m_showTasksWidget },
        { "showFilesWidget", m_showFilesWidget },
        { "showPrivacyWidget", m_showPrivacyWidget },
        { "reducedTransparency", m_reducedTransparency },
        { "reducedMotion", m_reducedMotion },
    };
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
        f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
    }
}

void LunaState::updateClock()
{
    const QDateTime now = QDateTime::currentDateTime();
    const QString nextClock = now.toString(QStringLiteral("HH:mm"));
    const QString nextDate = now.toString(QStringLiteral("ddd d MMM"));
    if (nextClock != m_clockText || nextDate != m_dateText) {
        m_clockText = nextClock;
        m_hourText = now.toString(QStringLiteral("HH"));
        m_minuteText = now.toString(QStringLiteral("mm"));
        m_dateText = nextDate;
        m_fullDateText = now.toString(QStringLiteral("dddd d MMMM"));
        m_shortDayText = now.toString(QStringLiteral("ddd"));
        m_dayNumText = now.toString(QStringLiteral("dd"));
        emit clockChanged();
    }
}

void LunaState::setDarkMode(bool value) { if (m_darkMode == value) return; m_darkMode = value; saveConfig(); emit appearanceChanged(); }
void LunaState::setAccentIndex(int index) { const int c = std::clamp(index, 0, 4); if (m_accentIndex == c) return; m_accentIndex = c; saveConfig(); emit appearanceChanged(); }
void LunaState::setWallpaperIndex(int index) { const int c = std::clamp(index, 0, 6); if (m_wallpaperIndex == c) return; m_wallpaperIndex = c; saveConfig(); emit appearanceChanged(); }
void LunaState::setGlassOpacity(double value) { const double c = std::clamp(value, 0.35, 0.95); if (qFuzzyCompare(m_glassOpacity, c)) return; m_glassOpacity = c; saveConfig(); emit appearanceChanged(); }
void LunaState::setRimGlow(double value) { const double c = std::clamp(value, 0.15, 1.0); if (qFuzzyCompare(m_rimGlow, c)) return; m_rimGlow = c; saveConfig(); emit appearanceChanged(); }
void LunaState::setUseLeftRail(bool value) { if (m_useLeftRail == value) return; m_useLeftRail = value; saveConfig(); emit layoutChanged(); }
void LunaState::setShowHeroClock(bool value) { if (m_showHeroClock == value) return; m_showHeroClock = value; saveConfig(); emit layoutChanged(); }
void LunaState::setShowSystemWidget(bool value) { if (m_showSystemWidget == value) return; m_showSystemWidget = value; saveConfig(); emit layoutChanged(); }
void LunaState::setShowTasksWidget(bool value) { if (m_showTasksWidget == value) return; m_showTasksWidget = value; saveConfig(); emit layoutChanged(); }
void LunaState::setShowFilesWidget(bool value) { if (m_showFilesWidget == value) return; m_showFilesWidget = value; saveConfig(); emit layoutChanged(); }
void LunaState::setShowPrivacyWidget(bool value) { if (m_showPrivacyWidget == value) return; m_showPrivacyWidget = value; saveConfig(); emit layoutChanged(); }
void LunaState::setActiveWorkspace(int ws) { const int c = std::clamp(ws, 1, 4); if (m_activeWorkspace == c) return; m_activeWorkspace = c; emit workspaceChanged(); }
void LunaState::setReducedTransparency(bool value) { if (m_reducedTransparency == value) return; m_reducedTransparency = value; saveConfig(); emit accessibilityChanged(); }
void LunaState::setReducedMotion(bool value) { if (m_reducedMotion == value) return; m_reducedMotion = value; saveConfig(); emit accessibilityChanged(); }
void LunaState::setFocusMode(bool value) { if (m_focusMode == value) return; m_focusMode = value; emit focusModeChanged(); }
void LunaState::setVolume(int value) { const int c = std::clamp(value, 0, 100); if (m_volume == c) return; m_volume = c; emit audioChanged(); }
void LunaState::setBrightness(int value) { const int c = std::clamp(value, 10, 100); if (m_brightness == c) return; m_brightness = c; emit displayChanged(); }

void LunaState::cycleWallpaper() { setWallpaperIndex((m_wallpaperIndex + 1) % 7); }
void LunaState::cyclePalette() { setAccentIndex((m_accentIndex + 1) % 5); }
void LunaState::toggleAppearance() { setDarkMode(!m_darkMode); }

void LunaState::resetCustomization()
{
    m_darkMode = true;
    m_accentIndex = 0;
    m_wallpaperIndex = 0;
    m_glassOpacity = 0.68;
    m_rimGlow = 0.55;
    m_useLeftRail = true;
    m_showHeroClock = true;
    m_showSystemWidget = true;
    m_showTasksWidget = true;
    m_showFilesWidget = true;
    m_showPrivacyWidget = true;
    saveConfig();
    emit appearanceChanged();
    emit layoutChanged();
}
