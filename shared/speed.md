- Start from what the brief gives you (paths, lines, commands, decisions). Do not rediscover it.
- Keep your context small: every turn gets slower as it grows. Locate with search (grep, `script_grep`), then read the
  lines around the hit. Read a large file, doc or script by line range or section, never whole; read a small one
  whole. Run independent reads, searches and calls in parallel, in one step.
- Read a file or script once; read it again only after it changed. Stop exploring once you know enough to do the work.
- Send long output (logs, dumps, anything over about 50 lines) to a file and search it. From Studio, return counts and
  short lists, never whole scripts or trees: every result is re-read on each later turn.
- Fix every error a check reports before you run it again.
