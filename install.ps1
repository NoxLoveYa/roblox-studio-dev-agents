<#
.SYNOPSIS
Installs the Roblox agents, and sets a game folder up to use them.

.EXAMPLE
./install.ps1
Installs the agents into ~/.config/opencode/agents.

.EXAMPLE
./install.ps1 -Project D:\Games\MyGame
Also turns on, for that game only, the Game Maker skills and the Roblox Studio and Blender MCP servers.

.EXAMPLE
./install.ps1 -GlobalSkills -Link
Also installs the skills for every project, as links that follow the skills repo.
#>
[CmdletBinding()]
param(
    # Game folders to set up: skills and MCP servers for those folders only.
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
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Read-Text([string] $path) { [IO.File]::ReadAllText($path).Replace("`r`n", "`n") }
function Write-Text([string] $path, [string] $text) { [IO.File]::WriteAllText($path, $text, $utf8) }
function ConvertTo-JsonString([string] $value) { ConvertTo-Json $value }

# 1. Rebuild the agent files: the rules every agent shares live once in shared/ and are copied between the
#    <!-- shared:name --> markers, so the copies cannot drift apart.
$shared = @{}
Get-ChildItem (Join-Path $root "shared") -Filter *.md | ForEach-Object {
    $shared[$_.BaseName] = (Read-Text $_.FullName).TrimEnd("`n")
}
$marker = [regex] '(?s)(<!-- shared:([a-z-]+) -->\n).*?(<!-- /shared:\2 -->)'
$frontmatter = [regex] '(?s)^(---\n.*?\n---\n)(.*)$'
$rebuilt = @()

function Update-Agent([string] $path, [string] $text) {
    if ((Read-Text $path) -cne $text) {
        Write-Text $path $text
        $script:rebuilt += Split-Path $path -Leaf
    }
}

foreach ($file in Get-ChildItem $agentsDir -Filter *.md) {
    if ($file.BaseName -eq "dev-modeller-go") { continue }
    $text = $marker.Replace((Read-Text $file.FullName), [System.Text.RegularExpressions.MatchEvaluator] {
        param($match)
        $name = $match.Groups[2].Value
        if (-not $shared.ContainsKey($name)) { throw "$($file.Name): shared/$name.md does not exist" }
        $match.Groups[1].Value + $shared[$name] + "`n" + $match.Groups[3].Value
    })
    Update-Agent $file.FullName $text
}

# dev-modeller-go is dev-modeller on the paid model: same body, its own frontmatter.
$go = Join-Path $agentsDir "dev-modeller-go.md"
$body = $frontmatter.Match((Read-Text (Join-Path $agentsDir "dev-modeller.md"))).Groups[2].Value
Update-Agent $go ($frontmatter.Match((Read-Text $go)).Groups[1].Value + $body)

# 2. Check the agents: every subagent an agent may spawn exists, and every subagent can be spawned by someone.
$agents = Get-ChildItem $agentsDir -Filter *.md
$names = $agents | ForEach-Object BaseName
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
        if ($names -notcontains $target) { $problems += "$($file.Name): allows subagent '$target', which is not in agents/" }
        $spawnable[$target] = $true
    }
}
foreach ($file in $agents) {
    $isSubagent = (Read-Text $file.FullName) -match '(?m)^mode: subagent\s*$'
    if ($isSubagent -and -not $spawnable.ContainsKey($file.BaseName)) {
        $problems += "$($file.Name): no agent is allowed to spawn it (add it to a permissions list)"
    }
}
if ($problems) { throw ("Agent check failed:`n  " + ($problems -join "`n  ")) }
if ($rebuilt) { "rebuilt from shared/: $($rebuilt -join ', ')" }
"checked $($agents.Count) agents"
if ($Check) { return }

# 3. Install the agents for every project.
$config = Join-Path $HOME ".config/opencode"
$dest = Join-Path $config "agents"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item -Path (Join-Path $agentsDir "*.md") -Destination $dest -Force
"installed $($agents.Count) agents into $dest"

if (-not $GlobalSkills -and -not $Project) {
    "next: ./install.ps1 -Project <game folder> turns the skills and the Studio and Blender tools on for a game"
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

# 6. A game folder: its own config turns on the skills and the MCP servers, which stay off everywhere else.
foreach ($folder in $Project) {
    if (-not (Test-Path $folder -PathType Container)) { throw "-Project '$folder' is not a folder" }
    $game = (Resolve-Path $folder).Path
    $file = Join-Path $game ".opencode/opencode.jsonc"
    if ((Test-Path $file) -and -not $Force) {
        "skipped $file (it exists; -Force replaces it)"
        continue
    }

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
        '  }'
        '}'
    )
    New-Item -ItemType Directory -Force -Path (Split-Path $file -Parent) | Out-Null
    Write-Text $file (($lines -join "`n") + "`n")
    "wrote $file ($($skillDirs.Count) skills, $($servers.Count) MCP servers)"

    $info = Join-Path $game ".git/info"
    if (Test-Path $info -PathType Container) {
        $exclude = Join-Path $info "exclude"
        $listed = (Test-Path $exclude) -and (Select-String -Path $exclude -Pattern '^\.opencode/opencode\.jsonc$' -Quiet)
        if (-not $listed) {
            Add-Content -Path $exclude -Value "`n# local OpenCode setup (roblox-studio-dev-agents)`n.opencode/opencode.jsonc"
        }
    } else {
        "note: $game is not a git checkout with its own .git folder; keep .opencode/opencode.jsonc out of commits"
    }
}
