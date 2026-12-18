#!/usr/bin/env bash
# Install or upgrade the AI Usage Monitor plasmoid for the current user.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$here/package/metadata.json")"
chmod +x "$here/package/contents/code/ai_usage.py"
if kpackagetool6 -t Plasma/Applet -l | grep -qx "$id"; then
    kpackagetool6 -t Plasma/Applet -u "$here/package"
else
    kpackagetool6 -t Plasma/Applet -i "$here/package"
fi
echo
echo "Installed $id."
echo "Add it: right-click the panel > Add or Manage Widgets > search 'AI Usage'."
echo "If an older version is already on the panel, restart Plasma to load the update:"
echo "  systemctl --user restart plasma-plasmashell"
