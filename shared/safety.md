- Write non-ASCII text (names, accents, dashes) only with your write and edit tools, never PowerShell `Set-Content`,
  `Out-File` or `>`, which save it garbled; grep your changed files for `â€|Ã|Â` before you report.
- Stop only processes you started, by PID, never by window title or name. Capture app or game windows only, never the
  whole screen.
- Wait on a live process by PID, with a timeout, never on a file alone, and never sleep longer than 30 s.
- A result that rests on muted runs or still frames says so: sounds nobody heard, motion nobody watched.
