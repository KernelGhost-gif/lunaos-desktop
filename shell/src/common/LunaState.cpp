// LunaOS Shell Runtime State
// SPDX-License-Identifier: GPL-3.0-only

#include "LunaState.h"

#include <QDateTime>
#include <QSettings>
#include <algorithm>

LunaState::LunaState(QObject *parent)
    : QObject(parent)
{
    const QSettings settings;
    m_spotlightStyle = std::clamp(settings.value(QStringLiteral("spotlight/style"), 0).toInt(), 0, 2);
    m_spotlightWidth = std::clamp(settings.value(QStringLiteral("spotlight/width"), 1).toInt(), 0, 2);
    m_spotlightSuggestions = settings.value(QStringLiteral("spotlight/suggestions"), true).toBool();

    updateClock();
    m_clockTimer.setInterval(15000);
    connect(&m_clockTimer, &QTimer::timeout, this, &LunaState::updateClock);
    m_clockTimer.start();

    // Brief staged splash transition while the compositor initializes surfaces.
    QTimer::singleShot(650, this, [this] {
        m_bootMessage = QStringLiteral("Connecting to portal display state…");
        emit bootMessageChanged();
    });
    QTimer::singleShot(1350, this, [this] {
        m_desktopReady = true;
        emit desktopReadyChanged();
    });
}

void LunaState::updateClock()
{
    const QDateTime now = QDateTime::currentDateTime();
    const QString nextClock = now.toString(QStringLiteral("HH:mm"));
    const QString nextDate = now.toString(QStringLiteral("ddd d MMM"));
    if (nextClock != m_clockText || nextDate != m_dateText) {
        m_clockText = nextClock;
        m_dateText = nextDate;
        emit clockChanged();
    }
}

void LunaState::setDarkMode(bool value)
{
    if (m_darkMode == value) {
        return;
    }
    m_darkMode = value;
    emit appearanceChanged();
}

void LunaState::setAccentIndex(int index)
{
    const int clamped = std::clamp(index, 0, 5);
    if (m_accentIndex == clamped) {
        return;
    }
    m_accentIndex = clamped;
    emit appearanceChanged();
}

void LunaState::setWallpaperIndex(int index)
{
    const int clamped = std::clamp(index, 0, 5);
    if (m_wallpaperIndex == clamped) {
        return;
    }
    m_wallpaperIndex = clamped;
    emit appearanceChanged();
}

void LunaState::setReducedTransparency(bool value)
{
    if (m_reducedTransparency == value) {
        return;
    }
    m_reducedTransparency = value;
    emit accessibilityChanged();
}

void LunaState::setReducedMotion(bool value)
{
    if (m_reducedMotion == value) {
        return;
    }
    m_reducedMotion = value;
    emit accessibilityChanged();
}

void LunaState::setFocusMode(bool value)
{
    if (m_focusMode == value) {
        return;
    }
    m_focusMode = value;
    emit focusModeChanged();
}

void LunaState::setVolume(int value)
{
    const int clamped = std::clamp(value, 0, 100);
    if (m_volume == clamped) {
        return;
    }
    m_volume = clamped;
    emit audioChanged();
}

void LunaState::setBrightness(int value)
{
    const int clamped = std::clamp(value, 10, 100);
    if (m_brightness == clamped) {
        return;
    }
    m_brightness = clamped;
    emit displayChanged();
}

void LunaState::setSpotlightStyle(int value)
{
    const int clamped = std::clamp(value, 0, 2);
    if (m_spotlightStyle == clamped) {
        return;
    }
    m_spotlightStyle = clamped;
    QSettings().setValue(QStringLiteral("spotlight/style"), m_spotlightStyle);
    emit spotlightSettingsChanged();
}

void LunaState::setSpotlightWidth(int value)
{
    const int clamped = std::clamp(value, 0, 2);
    if (m_spotlightWidth == clamped) {
        return;
    }
    m_spotlightWidth = clamped;
    QSettings().setValue(QStringLiteral("spotlight/width"), m_spotlightWidth);
    emit spotlightSettingsChanged();
}

void LunaState::setSpotlightSuggestions(bool value)
{
    if (m_spotlightSuggestions == value) {
        return;
    }
    m_spotlightSuggestions = value;
    QSettings().setValue(QStringLiteral("spotlight/suggestions"), m_spotlightSuggestions);
    emit spotlightSettingsChanged();
}

void LunaState::cycleWallpaper()
{
    setWallpaperIndex((m_wallpaperIndex + 1) % 6);
}

void LunaState::toggleAppearance()
{
    setDarkMode(!m_darkMode);
}
