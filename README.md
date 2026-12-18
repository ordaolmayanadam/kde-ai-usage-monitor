# AI Usage Monitor (KDE Plasma 6 widget)

A panel widget that shows your Claude plan limits (5-hour session and weekly) and
Claude Code token usage on this computer.

- **Panel:** a double-ring icon (outer = 5-hour limit, inner = weekly limit) and/or
  the values, labelled with text, icons or mini gauges. You choose which parts appear.
- **Popup (click):** bars for the 5-hour, weekly and per-model weekly limits with reset
  times, the weekly split by app (Claude Code / chats), and Claude Code tokens and
  estimated cost for the last 5 hours, today, 7 days and this month, per model.
- Middle-click the panel item, or use "Refresh Now" in its menu, to update immediately.

## Screenshots

Panel item, by *Value labels* setting:

| Style | Panel |
| --- | --- |
| Text | <img src="docs/screenshots/panel-text.png" width="145" alt="5h 13% · 7d 7%"> |
| Icons | <img src="docs/screenshots/panel-icons.png" width="145" alt="Chronometer icon 13%, calendar icon 7%"> |
| Mini gauges | <img src="docs/screenshots/panel-gauges.png" width="145" alt="Small ring 13%, small ring 7%"> |
| None | <img src="docs/screenshots/panel-none.png" width="145" alt="13% · 7%"> |
| Text, with the double-ring icon | <img src="docs/screenshots/panel-ring.png" width="145" alt="Double ring, 5h 13% · 7d 7%"> |

## Install

```sh
./install.sh
```

Then right-click the panel > **Add or Manage Widgets** > search **AI Usage**.
After updating an installed copy, restart Plasma: `systemctl --user restart plasma-plasmashell`.

Uninstall: `kpackagetool6 -t Plasma/Applet -r local.aiusagemonitor`

Requires Plasma 6 and `python3` (standard library only).

## Where the numbers come from

| Data | Source | Reliability |
| --- | --- | --- |
| 5-hour / weekly limit % and reset times | `https://api.anthropic.com/api/oauth/usage`, the endpoint Claude Code's `/usage` uses | Authoritative: includes claude.ai chats, other computers and Claude Code. **Undocumented**, so it can change without notice; the widget then shows an error and the last values received. |
| Tokens, requests, cost | `~/.claude/projects/**/*.jsonl` (Claude Code session logs) | Exact token counts for Claude Code **on this computer only**. Cost is an estimate at API list prices (`PRICES` in `ai_usage.py`); it is not what a subscription bills. |

The local logs cannot give limit percentages: Anthropic doesn't publish the token
budget behind each limit, and the limits also count usage outside Claude Code.

### Sign-in and privacy

- The helper reads Claude Code's OAuth access token from `~/.claude/.credentials.json`
  (or `$CLAUDE_CONFIG_DIR`) each time it calls the endpoint. The token is never printed,
  logged, cached or refreshed. Refreshing it from here could sign Claude Code out, so if
  the token has expired the widget asks you to use Claude Code once.
- The endpoint is called at most every 5 minutes by default (setting: *Data > Check plan
  limits at most every*); errors and HTTP 429 back off automatically.
- Caches live in `~/.cache/ai-usage-monitor/` (mode 0600): the processed limits and the
  per-file log aggregates, never the token.

## Layout

```
package/
  metadata.json
  contents/code/ai_usage.py      data helper, prints JSON
  contents/config/main.xml       settings schema
  contents/config/config.qml     settings pages
  contents/ui/main.qml           runs the helper, shared formatting
  contents/ui/CompactRepresentation.qml   panel item
  contents/ui/FullRepresentation.qml      popup
  contents/ui/LimitRow.qml, UsageGauge.qml
  contents/ui/configAppearance.qml, configData.qml
```

Run the helper by hand to debug: `python3 -I package/contents/code/ai_usage.py --pretty`
(options: `--force`, `--no-limits`, `--no-local`, `--api-interval N`).
