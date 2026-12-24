- Write non-ASCII text only with your write and edit tools, never PowerShell `Set-Content`, `Out-File` or `>`, which
  garble it; grep your changed files for `â€|Ã|Â` before you report.
- Stop only processes you started, by PID. Wait on a PID with a timeout, never on a file alone, and never sleep over 30 s.
- Capture app or game windows only, never the whole screen. Say when a result rests on muted runs or still frames.
- Start independent steps together (CPU cores - 2). Blender always runs headless, with no window; one GPU render at a
  time. Studio and Blockbench each do one thing at a time: run the rest headless or on repo files
  beside them. Heavy jobs use the machine's queue only when the project or the brief names one.
