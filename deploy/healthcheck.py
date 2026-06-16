#!/usr/bin/env python3
"""Exit 0 if data/dashboard.json was updated within max_age minutes."""
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

MAX_AGE_MIN = int(sys.argv[1]) if len(sys.argv) > 1 else 20
DASHBOARD = Path("data/dashboard.json")


def main():
    if not DASHBOARD.exists():
        print("missing data/dashboard.json", file=sys.stderr)
        return 1

    try:
        data = json.loads(DASHBOARD.read_text(encoding="utf-8"))
        ts = data.get("updated_at")
        if not ts:
            print("missing updated_at", file=sys.stderr)
            return 1
        updated = datetime.fromisoformat(ts.replace("Z", "+00:00"))
        age_min = (datetime.now(timezone.utc) - updated).total_seconds() / 60
        if age_min > MAX_AGE_MIN:
            print(f"stale {age_min:.1f}m > {MAX_AGE_MIN}m", file=sys.stderr)
            return 1
        return 0
    except Exception as exc:
        print(f"healthcheck error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
