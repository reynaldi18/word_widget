#!/usr/bin/env python3
"""Prints the Apple developer teams Xcode is signed in to, one per line: TEAM_ID<TAB>Team name."""
import plistlib
import subprocess
import sys

try:
    raw = subprocess.run(
        ["defaults", "export", "com.apple.dt.Xcode", "-"],
        capture_output=True, check=True,
    ).stdout
    prefs = plistlib.loads(raw)
except Exception:
    sys.exit(0)

seen = {}
for teams in (prefs.get("IDEProvisioningTeamByIdentifier") or {}).values():
    for team in teams or []:
        team_id = team.get("teamID")
        if team_id and team_id not in seen:
            seen[team_id] = team.get("teamName", "")

for team_id, name in seen.items():
    print(f"{team_id}\t{name}")
