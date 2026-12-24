// Bounded freedesktop .desktop entry parser shared by the shell and fuzz harness.
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <cstddef>
#include <optional>
#include <string>
#include <string_view>

namespace luna::desktop_entry {

inline constexpr std::size_t kMaxInputBytes = 1024U * 1024U;
inline constexpr std::size_t kMaxFieldBytes = 64U * 1024U;

struct Entry {
    std::string type;
    std::string name;
    std::string comment;
    std::string exec;
    std::string categories;
    std::string icon;
    bool noDisplay = false;
    bool hidden = false;
};

inline std::string_view trim(std::string_view value)
{
    constexpr std::string_view whitespace = " \t\r";
    const auto first = value.find_first_not_of(whitespace);
    if (first == std::string_view::npos) return {};
    const auto last = value.find_last_not_of(whitespace);
    return value.substr(first, last - first + 1);
}

inline bool equalsAsciiCaseInsensitive(std::string_view left, std::string_view right)
{
    if (left.size() != right.size()) return false;
    for (std::size_t i = 0; i < left.size(); ++i) {
        char a = left[i];
        char b = right[i];
        if (a >= 'A' && a <= 'Z') a = static_cast<char>(a - 'A' + 'a');
        if (b >= 'A' && b <= 'Z') b = static_cast<char>(b - 'A' + 'a');
        if (a != b) return false;
    }
    return true;
}

inline std::optional<Entry> parse(std::string_view input)
{
    if (input.size() > kMaxInputBytes || input.find('\0') != std::string_view::npos) {
        return std::nullopt;
    }

    Entry entry;
    bool inDesktopEntry = false;
    bool foundDesktopEntry = false;
    std::size_t position = 0;

    while (position < input.size()) {
        const std::size_t newline = input.find('\n', position);
        const std::size_t end = newline == std::string_view::npos ? input.size() : newline;
        const std::string_view line = trim(input.substr(position, end - position));
        position = newline == std::string_view::npos ? input.size() : newline + 1;

        if (line.empty() || line.front() == '#') continue;

        if (line.front() == '[' && line.back() == ']') {
            if (inDesktopEntry) break;
            inDesktopEntry = line == "[Desktop Entry]";
            foundDesktopEntry = foundDesktopEntry || inDesktopEntry;
            continue;
        }
        if (!inDesktopEntry) continue;

        const std::size_t equals = line.find('=');
        if (equals == std::string_view::npos || equals == 0) continue;
        const std::string_view key = trim(line.substr(0, equals));
        const std::string_view value = trim(line.substr(equals + 1));
        if (value.size() > kMaxFieldBytes) return std::nullopt;

        if (key == "Type") entry.type.assign(value);
        else if (key == "Name") entry.name.assign(value);
        else if (key == "Comment") entry.comment.assign(value);
        else if (key == "GenericName" && entry.comment.empty()) entry.comment.assign(value);
        else if (key == "Exec") entry.exec.assign(value);
        else if (key == "Categories") entry.categories.assign(value);
        else if (key == "Icon") entry.icon.assign(value);
        else if (key == "NoDisplay") entry.noDisplay = equalsAsciiCaseInsensitive(value, "true");
        else if (key == "Hidden") entry.hidden = equalsAsciiCaseInsensitive(value, "true");
    }

    if (!foundDesktopEntry) return std::nullopt;
    return entry;
}

} // namespace luna::desktop_entry
