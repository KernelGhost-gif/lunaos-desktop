// LunaOS External Wayland Surface Model
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QString>
#include <QVector>

struct ExternalWindow {
    QObject *shellSurface = nullptr;
    QObject *toplevel = nullptr;
    QString title;
    QString appId;
    int x = 120;
    int y = 96;
    int width = 820;
    int height = 540;
    bool active = true;
    bool minimized = false;
    bool maximized = false;
};

class WindowModel final : public QAbstractListModel {
    Q_OBJECT

public:
    enum Roles {
        ShellSurfaceRole = Qt::UserRole + 1,
        TitleRole,
        AppIdRole,
        XRole,
        YRole,
        WidthRole,
        HeightRole,
        ActiveRole,
        MinimizedRole,
        MaximizedRole,
    };

    explicit WindowModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void addWindow(QObject *shellSurface, QObject *toplevel);
    Q_INVOKABLE void removeWindow(int index);
    Q_INVOKABLE void focusWindow(int index);
    Q_INVOKABLE void setMinimized(int index, bool minimized);
    Q_INVOKABLE void toggleMaximize(int index);
    Q_INVOKABLE void moveWindow(int index, int x, int y);
    Q_INVOKABLE void resizeWindow(int index, int width, int height);

private:
    QVector<ExternalWindow> m_windows;
};
