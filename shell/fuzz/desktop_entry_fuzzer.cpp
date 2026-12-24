// SPDX-License-Identifier: GPL-3.0-only
#include "DesktopEntryParser.h"

#include <cstddef>
#include <cstdint>
#include <string_view>

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t *data, std::size_t size)
{
    if (size > luna::desktop_entry::kMaxInputBytes) return 0;
    const std::string_view input(reinterpret_cast<const char *>(data), size);
    const auto entry = luna::desktop_entry::parse(input);
    if (entry) {
        (void)entry->type.size();
        (void)entry->name.size();
        (void)entry->comment.size();
        (void)entry->exec.size();
        (void)entry->categories.size();
        (void)entry->icon.size();
        (void)entry->noDisplay;
        (void)entry->hidden;
    }
    return 0;
}
