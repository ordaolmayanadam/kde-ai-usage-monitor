#!/usr/bin/env python3
"""Data helper for the AI Usage Monitor plasmoid.

Prints one JSON object on stdout with two parts:

  limits  Claude subscription limits (5-hour session, weekly, per-model weekly),
          read from the endpoint Claude Code's /usage command uses. The OAuth
          access token is read from Claude Code's credentials file at run time;
          it is never printed, logged, cached or refreshed by this script.
  local   Token counts and API-equivalent cost of Claude Code requests made on
          this machine, parsed from ~/.claude/projects/**/*.jsonl.

Only the Python standard library is used.
"""

import argparse
import glob
import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timedelta

VERSION = "1.0.0"
USAGE_URL = "https://api.anthropic.com/api/oauth/usage"
OAUTH_BETA = "oauth-2025-04-20"
CACHE_VERSION = 2

# USD per million tokens: (input, output, cache read).
# Cache writes are priced from input: 1.25x for 5-minute, 2x for 1-hour entries.
# Longest prefix wins. Edit here when prices change.
PRICES = {
    "claude-fable-5-2": (8.00, 40.00, 0.20),
    "claude-mythos-5-2": (8.00, 40.00, 0.20),
    "claude-fable-5-1": (10.00, 50.00, 1.00),
    "claude-mythos-5-1": (10.00, 50.00, 1.00),
    "claude-fable-5": (10.00, 50.00, 1.00),
    "claude-opus-5-5": (4.00, 20.00, 0.20),
    "claude-opus-5": (5.00, 25.00, 0.50),
    "claude-opus-4-8": (5.00, 25.00, 0.50),
    "claude-opus-4-7": (5.00, 25.00, 0.50),
    "claude-opus-4-6": (5.00, 25.00, 0.50),
    "claude-opus-4-5": (5.00, 25.00, 0.50),
    "claude-opus-4": (15.00, 75.00, 1.50),
    "claude-sonnet-5-5": (2.00, 10.00, 0.10),
    "claude-sonnet-5": (2.00, 10.00, 0.20),
    "claude-sonnet-4": (3.00, 15.00, 0.30),
    "claude-haiku-5-5": (0.10, 0.50, 0.01),
    "claude-haiku-4-5": (1.00, 5.00, 0.10),
    "claude-3-5-haiku": (0.80, 4.00, 0.08),
}
FAST_MULTIPLIER = 2.0


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------

def claude_dir():
    return os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")


def cache_dir():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    path = os.path.join(base, "ai-usage-monitor")
    os.makedirs(path, mode=0o700, exist_ok=True)
    return path


def load_json(path, default):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return default


def save_json(path, data):
    tmp = path + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        json.dump(data, fh, separators=(",", ":"))
    os.replace(tmp, path)


def iso_now():
    return datetime.now().astimezone().isoformat(timespec="seconds")


def parse_ts(value):
    """ISO-8601 timestamp -> epoch seconds, or None."""
    if not value:
        return None
    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


def price_for(model):
    best = None
    for prefix, price in PRICES.items():
        if model.startswith(prefix) and (best is None or len(prefix) > len(best[0])):
            best = (prefix, price)
    return best[1] if best else None


# --------------------------------------------------------------------------
# subscription limits (endpoint)
# --------------------------------------------------------------------------

def read_oauth():
    path = os.path.join(claude_dir(), ".credentials.json")
    data = load_json(path, None)
    if not isinstance(data, dict) or not isinstance(data.get("claudeAiOauth"), dict):
        return None
    return data["claudeAiOauth"]


def fetch_limits(min_interval, force):
    """Return the processed limits section, using a cache between calls."""
    cache_path = os.path.join(cache_dir(), "limits.json")
    cache = load_json(cache_path, {})
    now = time.time()

    retry_after = cache.get("retry_after", 0)
    fresh = cache.get("data") and now - cache.get("fetched", 0) < min_interval
    if (fresh and not force) or (now < retry_after and cache.get("data")):
        return build_limits(cache, now)

    oauth = read_oauth()
    if oauth is None or not oauth.get("accessToken"):
        cache["error"] = "Not signed in to Claude Code (no OAuth credentials found)."
        return build_limits(cache, now)

    cache["plan"] = oauth.get("subscriptionType")
    expires = oauth.get("expiresAt")
    if isinstance(expires, (int, float)) and expires / 1000 < now:
        # Refreshing here could invalidate Claude Code's own session, so we don't.
        cache["error"] = "Claude Code login token expired. Use Claude Code once to renew it."
        return build_limits(cache, now)

    req = urllib.request.Request(USAGE_URL, headers={
        "Authorization": "Bearer " + oauth["accessToken"],
        "anthropic-beta": OAUTH_BETA,
        "Accept": "application/json",
        "User-Agent": "ai-usage-monitor/" + VERSION,
    })
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = json.load(resp)
        cache["data"] = slim_usage(raw)
        cache["fetched"] = now
        cache["error"] = None
        cache["retry_after"] = 0
    except urllib.error.HTTPError as exc:
        if exc.code == 401:
            cache["error"] = "Token rejected (401). Use Claude Code once to renew the login."
        elif exc.code == 429:
            try:
                wait = int(exc.headers.get("Retry-After", "900"))
            except ValueError:
                wait = 900
            cache["retry_after"] = now + max(wait, 300)
            cache["error"] = "Rate-limited by the usage endpoint; retrying later."
        else:
            cache["error"] = "Usage endpoint returned HTTP %d." % exc.code
            cache["retry_after"] = now + 120
    except (urllib.error.URLError, OSError, ValueError) as exc:
        cache["error"] = "Usage endpoint unreachable: %s" % getattr(exc, "reason", exc)
        cache["retry_after"] = now + 60

    save_json(cache_path, cache)
    return build_limits(cache, now)


def slim_usage(raw):
    """Keep only the fields the widget shows; the endpoint is undocumented."""

    def window(obj):
        if not isinstance(obj, dict) or obj.get("utilization") is None:
            return None
        pct = obj.get("utilization_precise", obj.get("utilization"))
        return {"percent": float(pct), "resets_at": obj.get("resets_at")}

    out = {
        "session": window(raw.get("five_hour")),
        "weekly": window(raw.get("seven_day")),
        "weekly_scoped": [],
        "breakdown": [],
        "meter": raw.get("meter") if isinstance(raw.get("meter"), dict) else None,
    }

    for item in raw.get("limits") or []:
        if not isinstance(item, dict):
            continue
        kind = item.get("kind")
        pct = item.get("percent_precise", item.get("percent"))
        if pct is None:
            continue
        entry = {"percent": float(pct), "resets_at": item.get("resets_at"),
                 "severity": item.get("severity")}
        if kind == "session" and out["session"] is None:
            out["session"] = entry
        elif kind == "weekly_all" and out["weekly"] is None:
            out["weekly"] = entry
        elif kind == "weekly_scoped":
            scope = item.get("scope") or {}
            model = scope.get("model") or {}
            entry["name"] = model.get("display_name") or item.get("scope_key") or "Scoped"
            out["weekly_scoped"].append(entry)

    # Older response shape: per-model weekly windows as top-level keys.
    if not out["weekly_scoped"]:
        for key, name in (("seven_day_opus", "Opus"), ("seven_day_sonnet", "Sonnet")):
            win = window(raw.get(key))
            if win:
                win["name"] = name
                out["weekly_scoped"].append(win)

    breakdown = raw.get("seven_day_breakdown") or {}
    for row in breakdown.get("rows") or []:
        if isinstance(row, dict) and row.get("display_name"):
            out["breakdown"].append({
                "name": row["display_name"],
                "share": row.get("percent"),
                "percent_of_limit": row.get("percent_of_limit"),
            })
    return out


def build_limits(cache, now):
    data = cache.get("data")
    fetched = cache.get("fetched")
    result = {
        "ok": bool(data),
        "error": cache.get("error"),
        "plan": cache.get("plan"),
        "fetched_at": datetime.fromtimestamp(fetched).astimezone().isoformat(timespec="seconds")
        if fetched else None,
        "age_seconds": int(now - fetched) if fetched else None,
    }
    if data:
        result.update(data)
    return result


# --------------------------------------------------------------------------
# local Claude Code logs
# --------------------------------------------------------------------------

def entry_from_line(line, horizon):
    """Parse one JSONL line -> (dedupe key, record) or None."""
    if '"usage"' not in line:
        return None
    try:
        obj = json.loads(line)
    except ValueError:
        return None
    msg = obj.get("message")
    if not isinstance(msg, dict) or not isinstance(msg.get("usage"), dict):
        return None
    model = msg.get("model") or ""
    if not model or model.startswith("<"):
        return None
    ts = parse_ts(obj.get("timestamp"))
    if ts is None or ts < horizon:
        return None
    u = msg["usage"]
    cc = u.get("cache_creation") if isinstance(u.get("cache_creation"), dict) else {}
    cw_total = u.get("cache_creation_input_tokens") or 0
    cw_1h = cc.get("ephemeral_1h_input_tokens") or 0
    cw_5m = cc.get("ephemeral_5m_input_tokens")
    if cw_5m is None:
        cw_5m = max(cw_total - cw_1h, 0)
    rec = [
        ts,
        model,
        u.get("input_tokens") or 0,
        u.get("output_tokens") or 0,
        cw_5m,
        cw_1h,
        u.get("cache_read_input_tokens") or 0,
        1 if u.get("speed") == "fast" else 0,
    ]
    key = "%s|%s" % (msg.get("id") or "", obj.get("requestId") or obj.get("uuid") or "")
    return key, rec


def scan_logs(horizon):
    """Incrementally parse all session logs; returns {dedupe key: record}."""
    cache_path = os.path.join(cache_dir(), "logs.json")
    cache = load_json(cache_path, {})
    if cache.get("version") != CACHE_VERSION or cache.get("horizon", 0) > horizon:
        cache = {"version": CACHE_VERSION, "files": {}}
    cache["horizon"] = horizon
    files_cache = cache["files"]

    pattern = os.path.join(claude_dir(), "projects", "**", "*.jsonl")
    seen_paths = set()
    for path in glob.iglob(pattern, recursive=True):
        try:
            st = os.stat(path)
        except OSError:
            continue
        if st.st_mtime < horizon:
            continue
        seen_paths.add(path)
        fc = files_cache.get(path)
        if fc and fc["size"] == st.st_size and fc["ino"] == st.st_ino:
            continue
        if not fc or st.st_size < fc["size"] or fc["ino"] != st.st_ino:
            fc = {"size": 0, "ino": st.st_ino, "entries": {}}
        try:
            with open(path, "rb") as fh:
                fh.seek(fc["size"])
                chunk = fh.read()
        except OSError:
            continue
        # Only consume complete lines; a partial last line is read next time.
        end = chunk.rfind(b"\n") + 1
        for raw in chunk[:end].splitlines():
            parsed = entry_from_line(raw.decode("utf-8", "replace"), horizon)
            if parsed:
                key, rec = parsed
                old = fc["entries"].get(key)
                # Streaming writes the same message several times; keep the most complete.
                if old is None or rec[3] >= old[3]:
                    fc["entries"][key] = rec
        fc["size"] += end
        files_cache[path] = fc

    for path in list(files_cache):
        if path not in seen_paths:
            del files_cache[path]
        else:
            entries = files_cache[path]["entries"]
            for key in [k for k, r in entries.items() if r[0] < horizon]:
                del entries[key]

    save_json(cache_path, cache)

    merged = {}
    for fc in files_cache.values():
        for key, rec in fc["entries"].items():
            old = merged.get(key)
            if old is None or rec[3] >= old[3]:
                merged[key] = rec
    return merged


def empty_bucket():
    return {"input": 0, "output": 0, "cache_write": 0, "cache_read": 0,
            "total": 0, "cost": 0.0, "requests": 0, "models": {}}


def add_to_bucket(bucket, rec):
    _, model, inp, out, cw5, cw1h, cr, fast = rec
    price = price_for(model)
    cost = 0.0
    if price:
        p_in, p_out, p_cr = price
        cost = (inp * p_in + out * p_out + cw5 * p_in * 1.25 + cw1h * p_in * 2.0
                + cr * p_cr) / 1_000_000
        if fast:
            cost *= FAST_MULTIPLIER
    total = inp + out + cw5 + cw1h + cr
    for target in (bucket, bucket["models"].setdefault(model, {
            "input": 0, "output": 0, "cache_write": 0, "cache_read": 0,
            "total": 0, "cost": 0.0, "requests": 0, "priced": bool(price)})):
        target["input"] += inp
        target["output"] += out
        target["cache_write"] += cw5 + cw1h
        target["cache_read"] += cr
        target["total"] += total
        target["cost"] += cost
        target["requests"] += 1


def finish_bucket(bucket):
    bucket["cost"] = round(bucket["cost"], 4)
    models = []
    for name, m in sorted(bucket["models"].items(), key=lambda kv: -kv[1]["cost"]):
        m["cost"] = round(m["cost"], 4)
        m["name"] = name
        models.append(m)
    bucket["models"] = models
    return bucket


def local_usage():
    now = datetime.now().astimezone()
    day_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    month_start = day_start.replace(day=1)
    week_start = now - timedelta(days=7)
    five_h_start = now - timedelta(hours=5)
    horizon = min(month_start, week_start).timestamp()

    records = scan_logs(horizon)
    buckets = {
        "last_5h": (five_h_start.timestamp(), empty_bucket()),
        "today": (day_start.timestamp(), empty_bucket()),
        "last_7d": (week_start.timestamp(), empty_bucket()),
        "month": (month_start.timestamp(), empty_bucket()),
    }
    for rec in records.values():
        for start, bucket in buckets.values():
            if rec[0] >= start:
                add_to_bucket(bucket, rec)
    out = {"ok": True, "error": None}
    for name, (_, bucket) in buckets.items():
        out[name] = finish_bucket(bucket)
    return out


# --------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--api-interval", type=int, default=300,
                    help="minimum seconds between usage-endpoint calls (default 300)")
    ap.add_argument("--force", action="store_true", help="ignore the endpoint cache interval")
    ap.add_argument("--no-limits", action="store_true", help="skip the usage endpoint")
    ap.add_argument("--no-local", action="store_true", help="skip parsing local logs")
    ap.add_argument("--pretty", action="store_true", help="indent the JSON output")
    args = ap.parse_args()

    result = {"version": VERSION, "generated_at": iso_now()}

    if args.no_limits:
        result["limits"] = {"ok": False, "disabled": True, "error": None}
    else:
        try:
            result["limits"] = fetch_limits(max(args.api_interval, 60), args.force)
        except Exception as exc:  # never break the widget
            result["limits"] = {"ok": False, "error": "Limits failed: %s" % exc}

    if args.no_local:
        result["local"] = {"ok": False, "disabled": True, "error": None}
    else:
        try:
            result["local"] = local_usage()
        except Exception as exc:
            result["local"] = {"ok": False, "error": "Log parsing failed: %s" % exc}

    json.dump(result, sys.stdout, indent=2 if args.pretty else None)
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
