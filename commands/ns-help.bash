#!/bin/bash

# ==============================================================================
# CATEGORY: Toolkit & Sync
# USAGE: ns-help [filter]
# DESCRIPTION: Auto-generated, color-grouped reference cheatsheet of every nanosecond command and alias.
# ==============================================================================
ns-help() {
    local filter="${1:-}"
    python3 - "$NANOSECOND_DIR" "$filter" <<'PY'
import glob, os, re, sys
from collections import defaultdict

root = sys.argv[1]
flt = sys.argv[2].lower() if len(sys.argv) > 2 else ""

groups = defaultdict(list)

for path in sorted(glob.glob(os.path.join(root, "commands", "*.bash"))):
    with open(path, encoding="utf-8", errors="replace") as f:
        text = f.read()
    # Extract every metadata block (a file may document multiple commands!)
    blocks = re.findall(
        r"# CATEGORY:\s*(.+?)\n# USAGE:\s*(.+?)\n# DESCRIPTION:\s*(.+?)\n",
        text,
    )
    for cat, usage, desc in blocks:
        cmd_name = usage.split()[0]
        if flt and flt not in f"{cat} {usage} {desc}".lower():
            continue
        groups[cat.strip()].append((usage.strip(), desc.strip()))

if not groups:
    print(f"No nanosecond commands matched '{flt}'.")
    sys.exit(0)

print("\033[1;36m==========================================================================\033[0m")
print(f"\033[1;36m  nanosecond Command Reference{f' (filter: {flt})' if flt else ''}\033[0m")
print("\033[1;36m==========================================================================\033[0m")

order = [
    "Hybrid Debian",
    "Package Management",
    "Terminal Aesthetics",
    "Disk & Hardware",
    "File Management",
    "Network",
    "System & Info",
    "Toolkit & Sync",
    "Text & Notes",
    "Media",
    "Security & Utilities",
    "Shortcuts & Aliases",
    "Fun & Games",
]
cats = [c for c in order if c in groups] + sorted(c for c in groups if c not in order)

for cat in cats:
    print(f"\n\033[1;33m[{cat}]\033[0m")
    for usage, desc in groups[cat]:
        print(f"  \033[1;32m{usage:<38}\033[0m {desc}")
print()
PY
}
