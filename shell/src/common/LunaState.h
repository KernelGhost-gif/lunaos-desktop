// LunaOS Shell Runtime State
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>

class LunaState final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool desktopReady READ desktopReady NOTIFY desktopReadyChanged)
    Q_PROPERTY(QString bootMessage READ bootMessage NOTIFY bootMessageChanged)
    Q_PROPERTY(QString clockText READ clockText NOTIFY clockChanged)
    Q_PROPERTY(QString dateText READ dateText NOTIFY clockChanged)
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY appearanceChanged)
    Q_PROPERTY(int accentIndex READ accentIndex WRITE setAccentIndex NOTIFY appearanceChanged)
    Q_PROPERTY(int wallpaperIndex READ wallpaperIndex WRITE setWallpaperIndex NOTIFY appearanceChanged)
    Q_PROPERTY(bool reducedTransparency READ reducedTransparency WRITE setReducedTransparency NOTIFY accessibilityChanged)
    Q_PROPERTY(bool reducedMotion READ reducedMotion WRITE setReducedMotion NOTIFY accessibilityChanged)
    Q_PROPERTY(bool focusMode READ focusMode WRITE setFocusMode NOTIFY focusModeChanged)
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY audioChanged)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY displayChanged)
    Q_PROPERTY(int spotlightStyle READ spotlightStyle WRITE setSpotlightStyle NOTIFY spotlightSettingsChanged)
    Q_PROPERTY(int spotlightWidth READ spotlightWidth WRITE setSpotlightWidth NOTIFY spotlightSettingsChanged)
    Q_PROPERTY(bool spotlightSuggestions READ spotlightSuggestions WRITE setSpotlightSuggestions NOTIFY spotlightSettingsChanged)
    Q_PROPERTY(QString activeSlot READ activeSlot CONSTANT)
    Q_PROPERTY(QString kernelPosture READ kernelPosture CONSTANT)
    Q_PROPERTY(QString lsmStack READ lsmStack CONSTANT)

public:
    explicit LunaState(QObject *parent = nullptr);

    bool desktopReady() const { return m_desktopReady; }
    QString bootMessage() const { return m_bootMessage; }
    QString clockText() const { return m_clockText; }
    QString dateText() const { return m_dateText; }
    bool darkMode() const { return m_darkMode; }
    int accentIndex() const { return m_accentIndex; }
    int wallpaperIndex() const { return m_wallpaperIndex; }
    bool reducedTransparency() const { return m_reducedTransparency; }
    bool reducedMotion() const { return m_reducedMotion; }
    bool focusMode() const { return m_focusMode; }
    int volume() const { return m_volume; }
    int brightness() const { return m_brightness; }
    int spotlightStyle() const { return m_spotlightStyle; }
    int spotlightWidth() const { return m_spotlightWidth; }
    bool spotlightSuggestions() const { return m_spotlightSuggestions; }
    QString activeSlot() const { return QStringLiteral("slot-b (verified target)"); }
    QString kernelPosture() const { return QStringLiteral("SELinux enforcing · Landlock ABI 5 · strict-desktop-v1"); }
    QString lsmStack() const { return QStringLiteral("landlock,lockdown,yama,integrity,selinux"); }

    void setDarkMode(bool value);
    void setAccentIndex(int index);
    void setWallpaperIndex(int index);
    void setReducedTransparency(bool value);
    void setReducedMotion(bool value);
    void setFocusMode(bool value);
    void setVolume(int value);
    void setBrightness(int value);
    void setSpotlightStyle(int value);
    void setSpotlightWidth(int value);
    void setSpotlightSuggestions(bool value);

    Q_INVOKABLE void cycleWallpaper();
    Q_INVOKABLE void toggleAppearance();

signals:
    void desktopReadyChanged();
    void bootMessageChanged();
    void clockChanged();
    void appearanceChanged();
    void accessibilityChanged();
    void focusModeChanged();
    void audioChanged();
    void displayChanged();
    void spotlightSettingsChanged();

private:
    void updateClock();

    bool m_desktopReady = false;
    QString m_bootMessage = QStringLiteral("Starting unprivileged Wayland shell…");
    QString m_clockText;
    QString m_dateText;
    bool m_darkMode = true;
    int m_accentIndex = 0;      // 0: Sapphire, 1: Cyan, 2: Indigo, 3: Emerald, 4: Rose, 5: Amber
    int m_wallpaperIndex = 0;   // 0: Midnight Tide, 1: Lunar Horizon, 2: Silver Mist
    bool m_reducedTransparency = false;
    bool m_reducedMotion = false;
    bool m_focusMode = false;
    int m_volume = 72;
    int m_brightness = 84;
    int m_spotlightStyle = 0;   // 0: Frost, 1: Aurora, 2: Slate
    int m_spotlightWidth = 1;   // 0: Compact, 1: Balanced, 2: Wide
    bool m_spotlightSuggestions = true;
    QTimer m_clockTimer;
};
