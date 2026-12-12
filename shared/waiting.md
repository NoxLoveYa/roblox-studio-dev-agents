Never wait blind. Before any wait, name what will end it: a live process (PID), a job in the pool, or a running
subagent. If nothing running will end it, do not wait: take the next step. Wait on the process itself (by PID, with a
timeout and progress output), never on a file, port or state alone; a polling loop is allowed only alongside a live
producer, checks at most every 30 s that the producer is still alive and exits at once when it is gone, and has a hard
cap of 5 minutes before it reports and re-checks. Never Start-Sleep or sleep longer than 30 s. Subagents notify you
when they finish: never sleep or poll for them.
