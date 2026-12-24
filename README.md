# roblox-studio-dev-agents

OpenCode / OpenChamber agents for building a Roblox game. Pick `rbx-orchestrator` in a game folder and prompt as usual.
It is the [opencode-agents](https://github.com/NoxLoveYa/opencode-agents) Orchestrator plus Roblox rules: it sends map,
modelling and video work to the Roblox specialists below, and everything else (code, review, design, git, web,
writing) to the opencode-agents workers, with the Roblox rules quoted into each brief.

| Work | Agent | Model, effort |
|------|-------|---------------|
| Dispatch, game design, planning, architecture, small edits, the commit | `rbx-orchestrator` (primary) | Opus 5.6, high |
| Map assembly: layout, placing models, terrain, dressing | `rbx-map` | Opus 5.6, high |
| Models, rigs, clips and textures, Roblox side: spec, limits, checks; Blender builds go to `blender` | `rbx-modeller` | Opus 5.6, high |
| Showcase videos, trailers, pitch reels, in-game cinematics: plan, stage, record, edit | `rbx-video` | Opus 5.6, high |
| Code (Studio and tool scripts, systems, audit fixes), review, design, git, web, writing | opencode-agents: `dev`, `frontend`, `audit`, `design`, `chores`, `web`, `writer` | see that repo |

## Install

```powershell
git clone --recurse-submodules https://github.com/NoxLoveYa/roblox-studio-dev-agents.git
./install.ps1                              # the opencode-agents pack, for every project
./install.ps1 -Project <path-to-your-game>     # and, for that game: the rbx-* agents, the skills and the Studio tools
```

The first line installs the opencode-agents pack from the `opencode-agents` submodule into `~/.config/opencode/`, and
removes Roblox agents an older version installed there.

`-Project` turns the Roblox side on for that folder only:

- `<game>/.opencode/agents/`: the rbx-* agents. `rbx-orchestrator.md` is built from the opencode-agents Orchestrator
  and this repo's Roblox section.
- `<game>/.opencode/opencode.jsonc`:
  - the [Game Maker skills](https://github.com/Brainrot-Corp/Game-Maker-Skills), read straight from a checkout next to
    this repo (cloned there when missing; `-SkillsRepo <path>` names another one), so a `git pull` in it updates them;
  - the Roblox Studio MCP server (built into Studio: enable it under Assistant > Settings > MCP Servers);
    `-Blockbench` adds Blockbench's. Blender needs no server: the `blender` agent runs it headless;
  - Studio permissions for the read-only workers: `audit` and `web` may not edit, insert, generate, upload, save, call
    Open Cloud or start Play in this game.

Both hold paths of your machine, so the script lists them in the game's `.git/info/exclude`: they are never
committed. Give several folders at once (`-Project <game-a>, <game-b>`); `-Force` replaces an existing `opencode.jsonc` (the
agents are always refreshed). Outside a set-up game folder the Roblox agents, skills and servers stay off, so they
cost no context and start no processes in your other projects.

Other switches: `-GlobalSkills` installs the skills for every project instead (`-Link` links them to the checkout
rather than copying), and `-Check` only rebuilds and checks the agent files. To take a newer opencode-agents, run
`git submodule update --remote opencode-agents`, commit the new pointer, and install again.

## Models

Every agent uses the Claude Agent provider (`claude-agent/opus`, `claude-agent/sonnet`, `claude-agent/haiku`); the
part after `#` is the effort. On another provider, change the `model:` line in each file.

## How a request runs

- The orchestrator splits the request by its routing table and dispatches independent parts together. Studio
  and Blockbench each do one thing at a time, so only parts on different apps, on repo files only, or in headless Blender
  run in parallel.
- Code that touches remotes, saves, purchases or cross-server data goes through `audit`, briefed with the Roblox
  checklist, before the commit. All its findings go to one new `dev` session, which fixes them all and runs the checks
  once.
- Checks stay minimal: it compiles, the log is clean, the project's existing check scripts run once in Edit. Play runs,
  captures and performance measures only when you ask for them. You test by hand.
- A part that takes one or two edits to repo files the orchestrator makes itself, and it commits once the checks pass.

## What the agents may not do

Rules in `permissions`, not only in prompts:

- `audit` and `web` cannot change a place, save it, upload, call Open Cloud or start Play in a set-up game folder.
- `rbx-modeller` and `rbx-video` cannot upload or call Open Cloud; `rbx-video` cannot save the place; `rbx-modeller`
  cannot push.
- `chores` asks before a force-push, `git reset --hard`, `git clean`, a branch delete, a restore or a stash drop
  (opencode-agents).

## Skills

The agents load these [Game Maker skills](https://github.com/Brainrot-Corp/Game-Maker-Skills) by name and say in
their report when one is missing: `roblox-game` (the hub, routes to the rest), `roblox-architecture`,
`roblox-studio-mcp`, `roblox-ui-system`, `game-profile`, `game-design-doc`, `economy-balancing`,
`roblox-monetization`, `blender-model-brief`, `hub-map-design`, `roblox-showcase-video`, `lighting-and-camera`,
`cinematics-and-onboarding`. When Studio is connected they also read Roblox's own skills and best practices through
the Studio MCP for current engine APIs. Blender builds go to the `blender` agent of
[blender-dev-agents](https://github.com/NoxLoveYa/blender-dev-agents), installed once for every project;
`rbx-modeller` calls it as a subagent.

## Change an agent

1. Edit `agents/<name>.md`. The rules every agent shares (Studio, sessions, processes, encoding, parallel work) live once
   in `shared/` and sit between `<!-- shared:name -->` markers in the agent files: edit them in `shared/`. Generic
   orchestration rules live in opencode-agents' `Orchestrator.md`.
2. A new agent: write its file with a `description` that says what it does and its model (the orchestrator routes by
   it), and add a row to the table above. `install.ps1` adds it to the orchestrator's allow list.
3. Run `./install.ps1 -Project <game folder>`. It copies the shared rules into every agent file, fails if an agent
   allows a subagent that does not exist or if no agent may spawn a subagent, then installs.
