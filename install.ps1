<#
.SYNOPSIS
Installs the opencode-agents pack for every project, and sets a Roblox game folder up with the rbx-* agents.

.EXAMPLE
./install.ps1
Installs the opencode-agents pack (submodule) into ~/.config/opencode and removes retired Roblox agents from there.

.EXAMPLE
./install.ps1 -Project <path-to-your-game>
Also turns on, for that game only, the rbx-* agents, the Game Maker skills and the Roblox Studio and Blender MCP
servers.

.EXAMPLE
./install.ps1 -GlobalSkills -Link
Also installs the skills for every project, as links that follow the skills repo.
#>
[CmdletBinding()]
param(
    # Game folders to set up: rbx-* agents, skills and MCP servers for those folders only.
    [string[]] $Project = @(),
    # A checkout of Game-Maker-Skills. Default: the folder next to this repo, cloned there when missing.
    [string] $SkillsRepo,
    # Install the skills for every project (~/.config/opencode/skills).
    [switch] $GlobalSkills,
    # With -GlobalSkills: link each skill to the repo instead of copying it.
    [switch] $Link,
    # With -Project: also turn on the Blockbench MCP server (Blockbench must be running when a session starts).
    [switch] $Blockbench,
    # With -Project: replace an existing .opencode/opencode.jsonc.
    [switch] $Force,
    # Only rebuild and check the agent files; install nothing.
    [switch] $Check
)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$agentsDir = Join-Path $root "agents"
$base = Join-Path $root "opencode-agents"
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Read-Text([string] $path) { [IO.File]::ReadAllText($path).Replace("`r`n", "`n") }
function Write-Text([string] $path, [string] $text) { [IO.File]::WriteAllText($path, $text, $utf8) }
function ConvertTo-JsonString([string] $value) { ConvertTo-Json $value }

if (-not (Test-Path (Join-Path $base "agents/Orchestrator.md"))) {
    git -C $root submodule update --init opencode-agents
    if ($LASTEXITCODE -ne 0) { throw "git submodule update failed: clone with --recurse-submodules" }
}
$baseAgents = Get-ChildItem (Join-Path $base "agents") -Filter *.md
$baseWorkers = $baseAgents | Where-Object BaseName -ne "Orchestrator"

# 1. Rebuild the agent files: the rules every agent shares live once in shared/ and are copied between the
#    <!-- shared:name --> markers, so the copies cannot drift apart. The orchestrator's allow list names every rbx-*
#    specialist and every opencode-agents worker.
$shared = @{}
Get-ChildItem (Join-Path $root "shared") -Filter *.md | ForEach-Object {
    $shared[$_.BaseName] = (Read-Text $_.FullName).TrimEnd("`n")
}
$marker = [regex] '(?s)(<!-- shared:([a-z-]+) -->\n).*?(<!-- /shared:\2 -->)'
$frontmatter = [regex] '(?s)^(---\n.*?\n---\n)(.*)$'
$orchestrator = Join-Path $agentsDir "rbx-orchestrator.md"
$rebuilt = @()

foreach ($file in Get-ChildItem $agentsDir -Filter *.md) {
    $text = $marker.Replace((Read-Text $file.FullName), [System.Text.RegularExpressions.MatchEvaluator] {
        param($match)
        $name = $match.Groups[2].Value
        if (-not $shared.ContainsKey($name)) { throw "$($file.Name): shared/$name.md does not exist" }
        $match.Groups[1].Value + $shared[$name] + "`n" + $match.Groups[3].Value
    })
    if ($file.FullName -eq $orchestrator) {
        $workers = @(Get-ChildItem $agentsDir -Filter *.md | Where-Object FullName -ne $orchestrator) + @($baseWorkers)
        $allow = $workers | ForEach-Object { "  - { action: subagent, resource: $($_.BaseName), effect: allow }`n" }
        $text = $text -replace '(?s)(# subagents:begin[^\n]*\n).*?(  # subagents:end)', "`$1$(-join $allow)`$2"
    }
    if ((Read-Text $file.FullName) -cne $text) {
        Write-Text $file.FullName $text
        $rebuilt += $file.Name
    }
}

# 2. Check the agents: every subagent an agent may spawn exists, and every rbx-* subagent can be spawned by someone.
$agents = Get-ChildItem $agentsDir -Filter *.md
# `blender` comes from blender-dev-agents, installed for every project; step 3 warns when it is missing.
$names = @($agents | ForEach-Object BaseName) + @($baseAgents | ForEach-Object BaseName) + "blender"
$spawnable = @{}
$problems = @()
foreach ($file in $agents) {
    $text = Read-Text $file.FullName
    foreach ($field in "description", "mode", "model") {
        if ($text -notmatch "(?m)^${field}: \S") { $problems += "$($file.Name): no '${field}:' in its frontmatter" }
    }
    $allows = [regex]::Matches($text, 'action:\s*subagent,\s*resource:\s*"?([^",}\s]+)"?,\s*effect:\s*allow')
    foreach ($allow in $allows) {
        $target = $allow.Groups[1].Value
        if ($names -notcontains $target) { $problems += "$($file.Name): allows subagent '$target', which does not exist" }
        $spawnable[$target] = $true
    }
}
foreach ($file in $agents) {
    $isSubagent = (Read-Text $file.FullName) -match '(?m)^mode: subagent\s*$'
    if ($isSubagent -and -not $spawnable.ContainsKey($file.BaseName)) {
        $problems += "$($file.Name): no agent is allowed to spawn it (add it to a permissions list)"
    }
}
$insert = '<!-- install.ps1 inserts the body of opencode-agents/agents/Orchestrator.md here. -->'
if (-not (Read-Text $orchestrator).Contains($insert)) { $problems += "rbx-orchestrator.md: the insert marker is missing" }
if ($problems) { throw ("Agent check failed:`n  " + ($problems -join "`n  ")) }
if ($rebuilt) { "rebuilt: $($rebuilt -join ', ')" }
"checked $($agents.Count) agents"
if ($Check) { return }

# 3. Every project: the opencode-agents pack. The Roblox agents are per game folder (step 6); remove the global copies
#    an older version of this script installed, so they stop showing in every session.
& (Join-Path $base "install.ps1")
if (-not (Test-Path (Join-Path $HOME ".config/opencode/agents/blender.md"))) {
    Write-Warning "blender-dev-agents is not installed: rbx-modeller has no blender agent for Blender builds."
}
$config = Join-Path $HOME ".config/opencode"
$retired = "roblox-studio-dev", "dev-coder", "dev-coder-deep", "dev-audit", "dev-research", "dev-mechanic",
    "dev-model-lead", "dev-modeller", "dev-modeller-go", "dev-map", "dev-video"
$retired + @($agents | ForEach-Object BaseName) | ForEach-Object { Join-Path $config "agents/$_.md" } |
    Where-Object { Test-Path $_ } | ForEach-Object { Remove-Item $_; "removed global $(Split-Path $_ -Leaf)" }

if (-not $GlobalSkills -and -not $Project) {
    "next: ./install.ps1 -Project <game folder> turns the rbx-* agents, the skills and the Studio and Blender tools on for a game"
    return
}

# 4. Find the skills, cloning them next to this repo when they are not there.
$skillsRoot = if ($SkillsRepo) { $SkillsRepo } else { Join-Path (Split-Path $root -Parent) "Game-Maker-Skills" }
if (-not (Test-Path (Join-Path $skillsRoot "skills"))) {
    if ($SkillsRepo) { throw "-SkillsRepo '$SkillsRepo' has no skills folder" }
    "cloning Game-Maker-Skills into $skillsRoot"
    git clone --quiet https://github.com/Brainrot-Corp/Game-Maker-Skills.git $skillsRoot
    if ($LASTEXITCODE -ne 0) { throw "git clone failed: pass -SkillsRepo <a checkout of Game-Maker-Skills>" }
}
$skills = (Resolve-Path (Join-Path $skillsRoot "skills")).Path
$skillDirs = Get-ChildItem $skills -Directory | Where-Object { Test-Path (Join-Path $_.FullName "SKILL.md") }
if (-not $skillDirs) { throw "no skills found in $skills" }

# 5. Skills for every project: a copy, or a link that follows the repo.
if ($GlobalSkills) {
    $skillsDest = Join-Path $config "skills"
    New-Item -ItemType Directory -Force -Path $skillsDest | Out-Null
    foreach ($skill in $skillDirs) {
        $target = Join-Path $skillsDest $skill.Name
        if (Test-Path $target) {
            $existing = Get-Item $target -Force
            # A link is removed as a link, so the repo it points to is left alone.
            if ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) { $existing.Delete() }
            else { Remove-Item $target -Recurse -Force }
        }
        if ($Link) { New-Item -ItemType Junction -Path $target -Target $skill.FullName | Out-Null }
        else { Copy-Item -Path $skill.FullName -Destination $target -Recurse }
    }
    "installed $($skillDirs.Count) skills into $skillsDest ($(if ($Link) { 'links' } else { 'copies' }))"
}

# 6. A game folder: its own agents and config turn on the rbx-* agents, the skills and the MCP servers, which stay off
#    everywhere else.
$body = $frontmatter.Match((Read-Text (Join-Path $base "agents/Orchestrator.md"))).Groups[2].Value.Trim()
$composed = (Read-Text $orchestrator).Replace($insert, $body)
# Read-only agents may look at a place but never change it, save it, publish from it or start Play.
$readOnly = "multi_edit", "insert_asset", "generate_*", "upload_image", "save_place", "open_cloud_invoke",
    "start_stop_play" | ForEach-Object { '{ "action": "Roblox_Studio_' + $_ + '", "resource": "*", "effect": "deny" }' }
$readOnlyJson = '[' + ($readOnly -join ', ') + ']'

foreach ($folder in $Project) {
    if (-not (Test-Path $folder -PathType Container)) { throw "-Project '$folder' is not a folder" }
    $game = (Resolve-Path $folder).Path

    $gameAgents = Join-Path $game ".opencode/agents"
    New-Item -ItemType Directory -Force -Path $gameAgents | Out-Null
    foreach ($file in $agents) {
        $text = if ($file.FullName -eq $orchestrator) { $composed } else { Read-Text $file.FullName }
        Write-Text (Join-Path $gameAgents $file.Name) $text
    }
    "installed $($agents.Count) rbx-* agents into $gameAgents"

    $file = Join-Path $game ".opencode/opencode.jsonc"
    if ((Test-Path $file) -and -not $Force) {
        "skipped $file (it exists; -Force replaces it)"
    } else {
        $servers = @()
        $studio = Join-Path $env:LOCALAPPDATA "Roblox\mcp.bat"
        if (-not (Test-Path $studio)) {
            Write-Warning "$studio is missing: open Roblox Studio and enable the MCP server in Assistant settings."
        }
        $servers += '"Roblox_Studio": { "type": "local", "command": ["cmd.exe", "/c", ' + (ConvertTo-JsonString $studio) +
            '], "timeout": { "catalog": 60000 } }'

        $blender = Get-Command blender-mcp -ErrorAction SilentlyContinue
        $blenderCommand = if ($blender) { ConvertTo-JsonString $blender.Source }
            elseif (Get-Command uvx -ErrorAction SilentlyContinue) { '"uvx", "blender-mcp"' }
        if ($blenderCommand) {
            $servers += '"blender": { "type": "local", "command": [' + $blenderCommand + '], "timeout": { "catalog": 60000 } }'
        } else {
            Write-Warning "blender-mcp is not installed (pip install blender-mcp): the Blender server was left out."
        }
        if ($Blockbench) {
            $servers += '"blockbench": { "type": "remote", "url": "http://localhost:3000/bb-mcp", "oauth": false }'
        }

        $lines = @(
            '{'
            '  "$schema": "https://opencode.ai/config.json",'
            '  // Written by roblox-studio-dev-agents/install.ps1 -Project. The paths are this machine''s, so the file is'
            '  // listed in .git/info/exclude and never committed. Delete it to turn the skills and servers off here.'
            '  "skills": [' + (ConvertTo-JsonString ($skills -replace '\\', '/')) + '],'
            '  "mcp": {'
            '    "servers": {'
            ('      ' + ($servers -join ",`n      "))
            '    }'
            '  },'
            '  "agents": {'
            ('    "audit": { "permissions": ' + $readOnlyJson + ' },')
            ('    "web": { "permissions": ' + $readOnlyJson + ' }')
            '  }'
            '}'
        )
        Write-Text $file (($lines -join "`n") + "`n")
        "wrote $file ($($skillDirs.Count) skills, $($servers.Count) MCP servers)"
    }

    $info = Join-Path $game ".git/info"
    if (Test-Path $info -PathType Container) {
        $exclude = Join-Path $info "exclude"
        $current = if (Test-Path $exclude) { Get-Content $exclude } else { @() }
        $missing = ".opencode/opencode.jsonc", ".opencode/agents/rbx-*.md" | Where-Object { $current -notcontains $_ }
        if ($missing) {
            Add-Content -Path $exclude -Value (@("", "# local OpenCode setup (roblox-studio-dev-agents)") + $missing)
        }
    } else {
        "note: $game is not a git checkout with its own .git folder; keep .opencode/opencode.jsonc and .opencode/agents/rbx-*.md out of commits"
    }
}
