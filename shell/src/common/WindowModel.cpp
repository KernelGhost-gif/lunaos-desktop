// LunaOS External Wayland Surface Model
// SPDX-License-Identifier: GPL-3.0-only

#include "WindowModel.h"

WindowModel::WindowModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

int WindowModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : static_cast<int>(m_windows.size());
}

QVariant WindowModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_windows.size()) {
        return {};
    }
    const auto &w = m_windows.at(index.row());
    switch (role) {
    case ShellSurfaceRole: return QVariant::fromValue(w.shellSurface);
    case TitleRole: return w.title;
    case AppIdRole: return w.appId;
    case XRole: return w.x;
    case YRole: return w.y;
    case WidthRole: return w.width;
    case HeightRole: return w.height;
    case ActiveRole: return w.active;
    case MinimizedRole: return w.minimized;
    case MaximizedRole: return w.maximized;
    default: return {};
    }
}

QHash<int, QByteArray> WindowModel::roleNames() const
{
    return {
        { ShellSurfaceRole, "shellSurface" },
        { TitleRole, "title" },
        { AppIdRole, "appId" },
        { XRole, "windowX" },
        { YRole, "windowY" },
        { WidthRole, "windowWidth" },
        { HeightRole, "windowHeight" },
        { ActiveRole, "active" },
        { MinimizedRole, "minimized" },
        { MaximizedRole, "maximized" },
    };
}

void WindowModel::addWindow(QObject *shellSurface, QObject *toplevel)
{
    const int offset = static_cast<int>(m_windows.size() % 6) * 28;
    const int idx = static_cast<int>(m_windows.size());
    beginInsertRows(QModelIndex(), idx, idx);
    ExternalWindow win;
    win.shellSurface = shellSurface;
    win.toplevel = toplevel;
    win.title = QStringLiteral("Sandboxed App");
    win.appId = QStringLiteral("org.lunaos.client");
    win.x = 120 + offset;
    win.y = 84 + offset;
    m_windows.push_back(win);
    endInsertRows();
    focusWindow(idx);
}

void WindowModel::removeWindow(int index)
{
    if (index < 0 || index >= m_windows.size()) {
        return;
    }
    beginRemoveRows(QModelIndex(), index, index);
    m_windows.removeAt(index);
    endRemoveRows();
}

void WindowModel::focusWindow(int index)
{
    if (index < 0 || index >= m_windows.size()) {
        return;
    }
    for (int i = 0; i < m_windows.size(); ++i) {
        const bool nextActive = (i == index);
        if (m_windows[i].active != nextActive) {
            m_windows[i].active = nextActive;
            emit dataChanged(this->index(i), this->index(i), { ActiveRole });
        }
    }
}

void WindowModel::setMinimized(int index, bool minimized)
{
    if (index < 0 || index >= m_windows.size()) {
        return;
    }
    m_windows[index].minimized = minimized;
    emit dataChanged(this->index(index), this->index(index), { MinimizedRole });
}

void WindowModel::toggleMaximize(int index)
{
    if (index < 0 || index >= m_windows.size()) {
        return;
    }
    m_windows[index].maximized = !m_windows[index].maximized;
    emit dataChanged(this->index(index), this->index(index), { MaximizedRole });
}

void WindowModel::moveWindow(int index, int x, int y)
{
    if (index < 0 || index >= m_windows.size()) {
        return;
    }
    m_windows[index].x = x;
    m_windows[index].y = y;
    emit dataChanged(this->index(index), this->index(index), { XRole, YRole });
}
