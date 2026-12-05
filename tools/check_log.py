"""Fails the build if a Godot run log shows script errors, or if the automated run didn't finish."""
import re
import sys

path = sys.argv[1]
text = open(path, encoding="utf-8", errors="replace").read()
bad = [line for line in text.splitlines()
       if re.search(r"SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Invalid get|Invalid set|Invalid access|Nonexistent function|Cannot call method", line)]
problems = []
if bad:
    problems.append("Script errors:\n" + "\n".join(bad[:60]))
if "AUTOPLAY DONE" not in text:
    problems.append("The automated run never reached the end (AUTOPLAY DONE missing).")
if problems:
    print("\n\n".join(problems))
    sys.exit(1)
print("Log clean:", [l for l in text.splitlines() if l.startswith("AUTOPLAY")])
