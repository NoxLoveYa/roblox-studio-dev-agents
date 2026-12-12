# roblox-studio-dev-agents

OpenCode / OpenChamber agents for building a Roblox game with Claude and DeepSeek. Switch to the `roblox-studio-dev`
agent and prompt as usual: it splits each request by kind of work and hands every part to a subagent whose model and
effort are fixed in its file, so the right model does each job whatever model you would otherwise have picked.

| Work | Agent | Model, effort |
|------|-------|---------------|
| Dispatch, game design, planning, architecture, small edits, the commit | `roblox-studio-dev` (primary) | Opus 5.5, high |
| Routine coding: tool and Studio scripts, kit fixes, features with a decided design, refactors, audit fixes | `dev-coder` | Sonnet 5.5, high |
| Hard coding: new systems, debugging an unknown cause, networking, saves, security, performance | `dev-coder-deep` | Opus 5.5, high |
| Review: read-only audit of code that touches remotes, saves, purchases or cross-server data | `dev-audit` | Opus 5.5, high |
| Research: questions and option comparisons from the code, docs and web | `dev-research` | Opus 5.5, medium |
| Modelling and animation: plans, briefs, checks renders and asserts | `dev-model-lead` | Opus 5.5, high |
| Modelling and animation: builds in Blender or Blockbench | `dev-modeller` | DeepSeek V4.1 Flash Free (OpenCode), high |
| The same, when the free model is rate-limited | `dev-modeller-go` | DeepSeek V4.1 Flash (OpenCode Go), high |
| Map assembly: layout, placing models, terrain, dressing | `dev-map` | Opus 5.5, high |
| Showcase videos, trailers, pitch reels, in-game cinematics: plan, stage, record, edit | `dev-video` | Opus 5.5, high |
| Mechanical: decided edits across many files, re-runs, exports, docs write-back, bulk git work, status | `dev-mechanic` | Haiku 5.5 |

## Install

```powershell
./install.ps1                              # the agents, for every project
./install.ps1 -Project D:\Games\MyGame     # and, for that game: the skills and the Studio and Blender tools
```

The first line copies `agents/*.md` to `~/.config/opencode/agents/`. OpenCode picks them up without a restart; pick
`roblox-studio-dev` in the agent list.

`-Project` writes `<game>/.opencode/opencode.jsonc`, which turns on for that folder only:

- the [Game Maker skills](https://github.com/Brainrot-Corp/Game-Maker-Skills), read straight from a checkout next to
  this repo (cloned there when missing; `-SkillsRepo <path>` names another one), so a `git pull` in it updates them;
- the Roblox Studio MCP server (built into Studio: enable it under Assistant > Settings > MCP Servers) and the Blender
  MCP server (`pip install blender-mcp`); `-Blockbench` adds Blockbench's.

The file holds paths of your machine, so the script lists it in the game's `.git/info/exclude`: it is never committed.
Give several folders at once (`-Project D:\A, D:\B`); `-Force` replaces an existing file. Outside a set-up game folder
the skills and the servers stay off, so they cost no context and start no processes in your other projects.

Other switches: `-GlobalSkills` installs the skills for every project instead (`-Link` links them to the checkout
rather than copying), and `-Check` only rebuilds and checks the agent files.

## Models

The ids use the Claude Agent provider (`claude-agent/opus`, `claude-agent/sonnet`, `claude-agent/haiku`) and OpenCode
for DeepSeek. To save usage, `dev-model-lead` sends every brief to the free `dev-modeller` first and moves it to the
paid `dev-modeller-go` only when the free model hits its rate or usage limit; the next brief tries the free one again.
On another provider, change the `model:` line in each file to that provider's id; the part after `#` is the effort.

## How a request runs

- The dispatcher splits the request by the table above and dispatches independent parts together. Studio, Blender and
  Blockbench each do one thing at a time, so only parts on different apps, or on files only, run in parallel.
- Code that touches remotes, saves, purchases or cross-server data goes through `dev-audit` before the commit. All its
  findings go to one new coder session, which fixes them all and runs the checks once.
- Checks stay minimal: it compiles, the log is clean, the project's existing check scripts run once in Edit. Play runs,
  captures and performance measures only when you ask for them. You test by hand.
- A part that takes one or two edits to repo files the dispatcher makes itself, and it commits once the checks pass:
  briefing those costs more than doing them.

## How it stays on the right models

- Each subagent's model is set in its file, not chosen at run time.
- The dispatcher may only spawn the role agents; `dev-model-lead` spawns the modelling workers. No other agent
  re-dispatches its own work.
- Briefs are self-contained and results are checked before they are reported. One subagent session does one brief
  and is never resumed: a change, a fix or a re-audit goes to a new session with a rebuilt brief, each sized to fit in
  200k tokens, and a running subagent finishes its brief whatever its context size.
- A model that can't be reached is reported to you; no agent silently does another role's work.
- Your project's `AGENTS.md` wins where it sets its own roles, models or rules. An explicit instruction for one task
  ("do it yourself", another model) wins for that task.

## What the agents may not do

Rules in each file's `permissions`, not only in its prompt:

- `dev-audit` and `dev-research` cannot edit files or scripts, insert or generate assets, save the place or start Play.
- Uploads and Open Cloud calls (`upload_image`, `open_cloud_invoke`) ask you first; the modelling workers and
  `dev-video` cannot make them at all. `dev-video` cannot save the place.
- `dev-mechanic` asks before a force-push, `git reset --hard`, `git clean`, a branch delete, a restore or a stash drop.

## Skills

The agents load these [Game Maker skills](https://github.com/Brainrot-Corp/Game-Maker-Skills) by name and say in
their report when one is missing: `roblox-game` (the hub, routes to the rest), `roblox-architecture`,
`roblox-studio-mcp`, `roblox-ui-system`, `game-profile`, `game-design-doc`, `economy-balancing`,
`roblox-monetization`, `blender-model-brief`, `hub-map-design`, `roblox-showcase-video`, `lighting-and-camera`,
`cinematics-and-onboarding`. When Studio is connected they also read Roblox's own skills and best practices through
the Studio MCP for current engine APIs.

## Change an agent

1. Edit `agents/<name>.md`. The rules every agent shares (waiting, sessions, speed, tools, Studio) live once in
   `shared/` and sit between `<!-- shared:name -->` markers in the agent files: edit them in `shared/`.
2. A new agent: write its file with a `description` that says what it does and its model (the dispatcher routes by
   it), add it to the `permissions` of the agent that may spawn it, and add a row to the table above.
3. Run `./install.ps1`. It copies the shared rules into every agent file, gives `dev-modeller-go` the body of
   `dev-modeller`, fails if an agent allows a subagent that does not exist or if no agent may spawn a subagent, then
   installs.
