// SPDX-License-Identifier: GPL-3.0-only
#include "DesktopEntryParser.h"

#include <string>

int main()
{
    constexpr std::string_view valid =
        "[Desktop Entry]\r\n"
        "Type=Application\r\n"
        "Name=Calendar\r\n"
        "GenericName=Personal calendar\r\n"
        "Exec=calendar --new-window\r\n"
        "Categories=Office;Calendar;\r\n"
        "Icon=calendar\r\n";

    const auto parsed = luna::desktop_entry::parse(valid);
    if (!parsed || parsed->type != "Application" || parsed->name != "Calendar"
        || parsed->comment != "Personal calendar"
        || parsed->exec != "calendar --new-window"
        || parsed->categories != "Office;Calendar;" || parsed->icon != "calendar"
        || parsed->hidden || parsed->noDisplay) {
        return 1;
    }

    const auto hidden = luna::desktop_entry::parse(
        "[Desktop Entry]\nType=Application\nName=Hidden\nExec=hidden\nHidden=TrUe\n");
    if (!hidden || !hidden->hidden) return 2;

    const auto noDisplay = luna::desktop_entry::parse(
        "[Desktop Entry]\nType=Application\nName=Internal\nExec=internal\nNoDisplay=true\n");
    if (!noDisplay || !noDisplay->noDisplay) return 3;

    if (luna::desktop_entry::parse("[Other]\nName=Not an app\n")) return 4;
    if (luna::desktop_entry::parse(std::string("[Desktop Entry]\nName=") + std::string(luna::desktop_entry::kMaxFieldBytes + 1, 'x'))) return 5;
    if (luna::desktop_entry::parse(std::string("[Desktop Entry]\n") + std::string(luna::desktop_entry::kMaxInputBytes + 1, 'x'))) return 6;

    std::string embeddedNul = "[Desktop Entry]\nName=Bad";
    embeddedNul.push_back('\0');
    embeddedNul += "\nExec=bad\n";
    if (luna::desktop_entry::parse(embeddedNul)) return 7;

    return 0;
}
