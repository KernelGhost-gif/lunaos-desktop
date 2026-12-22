// LunaOS Shell Runtime State & Persisted Customization (~/.config/lunaos/theme.json)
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
    Q_PROPERTY(QString hourText READ hourText NOTIFY clockChanged)
    Q_PROPERTY(QString minuteText READ minuteText NOTIFY clockChanged)
    Q_PROPERTY(QString dateText READ dateText NOTIFY clockChanged)
    Q_PROPERTY(QString fullDateText READ fullDateText NOTIFY clockChanged)
    Q_PROPERTY(QString shortDayText READ shortDayText NOTIFY clockChanged)
    Q_PROPERTY(QString dayNumText READ dayNumText NOTIFY clockChanged)

    // Appearance & mineral glass customization
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY appearanceChanged)
    Q_PROPERTY(int accentIndex READ accentIndex WRITE setAccentIndex NOTIFY appearanceChanged)
    Q_PROPERTY(int wallpaperIndex READ wallpaperIndex WRITE setWallpaperIndex NOTIFY appearanceChanged)
    Q_PROPERTY(double glassOpacity READ glassOpacity WRITE setGlassOpacity NOTIFY appearanceChanged)
    Q_PROPERTY(double rimGlow READ rimGlow WRITE setRimGlow NOTIFY appearanceChanged)
    Q_PROPERTY(bool useLeftRail READ useLeftRail WRITE setUseLeftRail NOTIFY layoutChanged)
    Q_PROPERTY(bool showHeroClock READ showHeroClock WRITE setShowHeroClock NOTIFY layoutChanged)
    Q_PROPERTY(bool showSystemWidget READ showSystemWidget WRITE setShowSystemWidget NOTIFY layoutChanged)
    Q_PROPERTY(bool showTasksWidget READ showTasksWidget WRITE setShowTasksWidget NOTIFY layoutChanged)
    Q_PROPERTY(bool showFilesWidget READ showFilesWidget WRITE setShowFilesWidget NOTIFY layoutChanged)
    Q_PROPERTY(bool showPrivacyWidget READ showPrivacyWidget WRITE setShowPrivacyWidget NOTIFY layoutChanged)
    Q_PROPERTY(int activeWorkspace READ activeWorkspace WRITE setActiveWorkspace NOTIFY workspaceChanged)

    Q_PROPERTY(bool reducedTransparency READ reducedTransparency WRITE setReducedTransparency NOTIFY accessibilityChanged)
    Q_PROPERTY(bool reducedMotion READ reducedMotion WRITE setReducedMotion NOTIFY accessibilityChanged)
    Q_PROPERTY(bool focusMode READ focusMode WRITE setFocusMode NOTIFY focusModeChanged)
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY audioChanged)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY displayChanged)
    Q_PROPERTY(QString activeSlot READ activeSlot CONSTANT)
    Q_PROPERTY(QString kernelPosture READ kernelPosture CONSTANT)
    Q_PROPERTY(QString lsmStack READ lsmStack CONSTANT)

public:
    explicit LunaState(QObject *parent = nullptr);

    bool desktopReady() const { return m_desktopReady; }
    QString bootMessage() const { return m_bootMessage; }
    QString clockText() const { return m_clockText; }
    QString hourText() const { return m_hourText; }
    QString minuteText() const { return m_minuteText; }
    QString dateText() const { return m_dateText; }
    QString fullDateText() const { return m_fullDateText; }
    QString shortDayText() const { return m_shortDayText; }
    QString dayNumText() const { return m_dayNumText; }

    bool darkMode() const { return m_darkMode; }
    int accentIndex() const { return m_accentIndex; }
    int wallpaperIndex() const { return m_wallpaperIndex; }
    double glassOpacity() const { return m_glassOpacity; }
    double rimGlow() const { return m_rimGlow; }
    bool useLeftRail() const { return m_useLeftRail; }
    bool showHeroClock() const { return m_showHeroClock; }
    bool showSystemWidget() const { return m_showSystemWidget; }
    bool showTasksWidget() const { return m_showTasksWidget; }
    bool showFilesWidget() const { return m_showFilesWidget; }
    bool showPrivacyWidget() const { return m_showPrivacyWidget; }
    int activeWorkspace() const { return m_activeWorkspace; }

    bool reducedTransparency() const { return m_reducedTransparency; }
    bool reducedMotion() const { return m_reducedMotion; }
    bool focusMode() const { return m_focusMode; }
    int volume() const { return m_volume; }
    int brightness() const { return m_brightness; }
    QString activeSlot() const { return QStringLiteral("slot-b"); }
    QString kernelPosture() const { return QStringLiteral("SELinux enforcing · Landlock ABI 5 · strict-desktop-v1"); }
    QString lsmStack() const { return QStringLiteral("landlock,lockdown,yama,integrity,selinux"); }

    void setDarkMode(bool value);
    void setAccentIndex(int index);
    void setWallpaperIndex(int index);
    void setGlassOpacity(double value);
    void setRimGlow(double value);
    void setUseLeftRail(bool value);
    void setShowHeroClock(bool value);
    void setShowSystemWidget(bool value);
    void setShowTasksWidget(bool value);
    void setShowFilesWidget(bool value);
    void setShowPrivacyWidget(bool value);
    void setActiveWorkspace(int ws);
    void setReducedTransparency(bool value);
    void setReducedMotion(bool value);
    void setFocusMode(bool value);
    void setVolume(int value);
    void setBrightness(int value);

    Q_INVOKABLE void cycleWallpaper();
    Q_INVOKABLE void cyclePalette();
    Q_INVOKABLE void toggleAppearance();
    Q_INVOKABLE void resetCustomization();

signals:
    void desktopReadyChanged();
    void bootMessageChanged();
    void clockChanged();
    void appearanceChanged();
    void layoutChanged();
    void workspaceChanged();
    void accessibilityChanged();
    void focusModeChanged();
    void audioChanged();
    void displayChanged();

private:
    QString configPath() const;
    void loadConfig();
    void saveConfig() const;
    void updateClock();

    bool m_desktopReady = false;
    QString m_bootMessage = QStringLiteral("Starting LunaOS…");
    QString m_clockText;
    QString m_hourText;
    QString m_minuteText;
    QString m_dateText;
    QString m_fullDateText;
    QString m_shortDayText;
    QString m_dayNumText;

    bool m_darkMode = true;
    int m_accentIndex = 0;      // 0: Misty Pine, 1: Sea Glass, 2: Dusk Iris, 3: Amber Smoke, 4: Glacier Slate
    int m_wallpaperIndex = 0;   // 0: Misty Pine, 1: Silk Dark, 2: Bridge Sunrise, 3: Bridge Night, 4: Bridge Dusk, 5: Bridge Day, 6: Silk Light
    double m_glassOpacity = 0.68;
    double m_rimGlow = 0.55;
    bool m_useLeftRail = true;
    bool m_showHeroClock = true;
    bool m_showSystemWidget = true;
    bool m_showTasksWidget = true;
    bool m_showFilesWidget = true;
    bool m_showPrivacyWidget = true;
    int m_activeWorkspace = 1;

    bool m_reducedTransparency = false;
    bool m_reducedMotion = false;
    bool m_focusMode = false;
    int m_volume = 70;
    int m_brightness = 85;
    QTimer m_clockTimer;
};
