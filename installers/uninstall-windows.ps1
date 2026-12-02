<#
.SYNOPSIS
    Waypost Notes - Guided Windows Uninstaller (Copilot & Antigravity Editions)

.DESCRIPTION
    Cleanly removes everything installed by install-windows.ps1:
      - Unregisters the Waypost Notes vault from Obsidian's obsidian.json
      - Removes Syncthing folder registration, startup shortcut, and optional Syncthing app
      - Removes Antigravity global rules/skills wiring (~/.gemini/config/plugins/user-profile)
      - Removes Full Kit Python virtual environment (~/.gemini/tools/.venv) and Granola OAuth cache
      - Optionally deletes the Waypost Notes vault folder (requires explicit DELETE confirmation)
      - Optionally uninstalls desktop apps (Obsidian, Google Antigravity, Granola, Syncthing)

    Safety guardrails:
      - Never uninstalls OneDrive, Google Drive, or system Python.
      - Supports -DryRun to preview every action without deleting anything.
      - Never touches other non-Waypost vaults registered in Obsidian.

.EXAMPLE
    .\uninstall-windows.ps1
    .\uninstall-windows.ps1 -DryRun
    .\uninstall-windows.ps1 -VaultPath "C:\Temp\WaypostTest" -KeepApps
#>

[CmdletBinding()]
param(
    [string]$VaultPath = "",
    [switch]$RemoveVault,
    [switch]$RemoveApps,
    [switch]$KeepApps,
    [switch]$RemoveGlobalAIWiring,
    [switch]$RemovePythonTools,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

function Write-Header($Text) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
}

function Ask-YesNo($Prompt, $DefaultYes = $false) {
    $suffix = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
    $ans = (Read-Host "$Prompt $suffix").Trim().ToLower()
    if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
    return ($ans -eq "y" -or $ans -eq "yes")
}

function Find-WaypostVaults {
    $found = New-Object System.Collections.Generic.List[string]
    $seen = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)

    $addCandidate = {
        param($p)
        if ($p -and (Test-Path $p)) {
            $resolved = (Resolve-Path $p).Path
            if ($seen.Add($resolved)) { [void]$found.Add($resolved) }
        }
    }

    # 1. Check Obsidian's obsidian.json for WaypostNotes* entries
    $obsCfgPath = Join-Path $env:APPDATA "obsidian\obsidian.json"
    if (Test-Path $obsCfgPath) {
        try {
            $cfg = Get-Content $obsCfgPath -Raw | ConvertFrom-Json
            if ($cfg.vaults) {
                foreach ($prop in $cfg.vaults.PSObject.Properties) {
                    $vp = $prop.Value.path
                    if ($vp -and ($vp -match "WaypostNotes") -and (Test-Path $vp)) {
                        & $addCandidate $vp
                    }
                }
            }
        } catch {}
    }

    # 2. Check standard local, OneDrive, and Google Drive locations
    $names = @("WaypostNotesCopilot", "WaypostNotes")
    $roots = New-Object System.Collections.Generic.List[string]
    [void]$roots.Add((Join-Path $env:USERPROFILE "Documents"))
    foreach ($od in @($env:OneDrive, $env:OneDriveConsumer, $env:OneDriveCommercial)) {
        if ($od -and (Test-Path $od)) { [void]$roots.Add((Join-Path $od "Obsidian")) }
    }
    try {
        foreach ($drive in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
            if ($drive.Root -and ($drive.Root -ne "C:\")) {
                $myDrive = Join-Path $drive.Root "My Drive\Obsidian"
                if (Test-Path $myDrive) { [void]$roots.Add($myDrive) }
            }
        }
    } catch {}

    foreach ($r in $roots) {
        foreach ($n in $names) {
            & $addCandidate (Join-Path $r $n)
        }
    }

    return $found
}

Write-Header "Waypost Notes - Windows Uninstaller"
if ($DryRun) {
    Write-Host "[DRY RUN MODE] No files, settings, or apps will actually be removed." -ForegroundColor Yellow
    Write-Host ""
}

# 1. Locate Vault Folder(s)
$targetVaults = New-Object System.Collections.Generic.List[string]
if ($VaultPath) {
    $cleanPath = $VaultPath.Trim('"').Trim()
    if (Test-Path $cleanPath) {
        [void]$targetVaults.Add((Resolve-Path $cleanPath).Path)
    } else {
        Write-Host "[i] Specified vault path not found on disk: $cleanPath (will still check Obsidian config)." -ForegroundColor Yellow
        [void]$targetVaults.Add($cleanPath)
    }
} else {
    $detected = Find-WaypostVaults
    if ($detected.Count -eq 1) {
        Write-Host "[+] Found Waypost Notes vault: $($detected[0])" -ForegroundColor Green
        [void]$targetVaults.Add($detected[0])
    } elseif ($detected.Count -gt 1) {
        Write-Host "Multiple Waypost Notes vaults detected:" -ForegroundColor Yellow
        for ($i = 0; $i -lt $detected.Count; $i++) {
            Write-Host "  [$($i + 1)] $($detected[$i])"
        }
        Write-Host "  [A] All detected Waypost Notes vaults"
        Write-Host "  [S] Skip vault removal"
        $vpick = (Read-Host "Choose which vault to target [Default: A]").Trim().ToUpper()
        if ($vpick -eq "S") {
            # leave empty
        } elseif ($vpick -match '^\d+$' -and [int]$vpick -ge 1 -and [int]$vpick -le $detected.Count) {
            [void]$targetVaults.Add($detected[[int]$vpick - 1])
        } else {
            foreach ($d in $detected) { [void]$targetVaults.Add($d) }
        }
    } else {
        Write-Host "[i] No Waypost Notes vault folder auto-detected." -ForegroundColor Yellow
        $manualPath = (Read-Host "Paste your Waypost Notes vault path (or press Enter to skip vault removal)").Trim('"').Trim()
        if ($manualPath) { [void]$targetVaults.Add($manualPath) }
    }
}

# 2. Confirm What to Remove
$doDeleteVault = $false
if ($targetVaults.Count -gt 0) {
    if ($RemoveVault) {
        $doDeleteVault = $true
    } else {
        Write-Host ""
        Write-Host "Vault folder(s) targeted:" -ForegroundColor Yellow
        foreach ($tv in $targetVaults) { Write-Host "  - $tv" }
        Write-Host "WARNING: Deleting a vault folder permanently removes all notes inside it." -ForegroundColor Red
        $confirmWord = (Read-Host "Type DELETE to permanently delete the vault folder(s), or press Enter to KEEP your notes").Trim()
        if ($confirmWord -ceq "DELETE") {
            $doDeleteVault = $true
        } else {
            Write-Host "[+] Keeping your vault folder(s) intact (will still unregister from Obsidian/Syncthing)." -ForegroundColor Green
        }
    }
}

$doRemoveGlobalWiring = if ($RemoveGlobalAIWiring) { $true } else {
    Ask-YesNo "Remove Antigravity global user-profile rules/skills (~/.gemini/config/plugins/user-profile)?" $false
}

$doRemovePythonTools = if ($RemovePythonTools) { $true } else {
    Ask-YesNo "Remove Waypost Python venv (~/.gemini/tools/.venv) and Granola OAuth token (~/.gemini/tools/granola)?" $true
}

$doRemoveApps = $false
if ($RemoveApps) {
    $doRemoveApps = $true
} elseif (-not $KeepApps) {
    Write-Host ""
    Write-Host "Desktop apps installed by Waypost Notes: Obsidian, Granola, Google Antigravity, Syncthing." -ForegroundColor Yellow
    Write-Host "(OneDrive, Google Drive, and system Python are NEVER uninstalled automatically.)" -ForegroundColor DarkGray
    $doRemoveApps = Ask-YesNo "Uninstall desktop apps installed by Waypost Notes (you will confirm each app)?" $false
}

# 3. Unregister Vault(s) from Obsidian
Write-Header "Step 1 of 4: Unregistering Vault(s) from Obsidian"
$obsCfgPath = Join-Path $env:APPDATA "obsidian\obsidian.json"
if ($targetVaults.Count -gt 0 -and (Test-Path $obsCfgPath)) {
    try {
        $cfg = Get-Content $obsCfgPath -Raw | ConvertFrom-Json
        if ($cfg.vaults) {
            $keysToRemove = @()
            foreach ($prop in $cfg.vaults.PSObject.Properties) {
                foreach ($tv in $targetVaults) {
                    if ($prop.Value.path -and ($prop.Value.path.TrimEnd('\') -ieq $tv.TrimEnd('\'))) {
                        $keysToRemove += $prop.Name
                    }
                }
            }
            if ($keysToRemove.Count -gt 0) {
                foreach ($k in $keysToRemove) {
                    if ($DryRun) {
                        Write-Host "[DRY RUN] Would remove vault registration '$k' from $obsCfgPath" -ForegroundColor Cyan
                    } else {
                        $cfg.vaults.PSObject.Properties.Remove($k)
                    }
                }
                if (-not $DryRun) {
                    $cfg | ConvertTo-Json -Depth 6 | Set-Content -Path $obsCfgPath -Encoding UTF8
                    Write-Host "[+] Removed $($keysToRemove.Count) Waypost vault registration(s) from Obsidian." -ForegroundColor Green
                }
            } else {
                Write-Host "[i] No matching Waypost entries found in obsidian.json."
            }
        }
    } catch {
        Write-Host "[!] Could not update obsidian.json automatically: $_" -ForegroundColor Yellow
    }
} else {
    Write-Host "[i] Skipped (no obsidian.json or no target vault)."
}

# 4. Remove Syncthing Wiring & Startup Shortcut
Write-Header "Step 2 of 4: Cleaning Up Syncthing & Local Tool Wiring"

$stExe = Get-Command syncthing -ErrorAction SilentlyContinue
if ($stExe) {
    foreach ($stId in @("waypost-notes", "waypost-notes-copilot")) {
        if ($DryRun) {
            Write-Host "[DRY RUN] Would remove Syncthing folder ID '$stId' if present." -ForegroundColor Cyan
        } else {
            try { & $stExe.Source cli config folders delete --id $stId 2>$null | Out-Null } catch {}
        }
    }
    Write-Host "[+] Cleaned Waypost folder registrations from Syncthing (if present)." -ForegroundColor Green
}

$startupLnk = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup\Syncthing.lnk"
if (Test-Path $startupLnk) {
    if ($DryRun) {
        Write-Host "[DRY RUN] Would delete startup shortcut: $startupLnk" -ForegroundColor Cyan
    } else {
        Remove-Item -Path $startupLnk -Force -ErrorAction SilentlyContinue
        Write-Host "[+] Removed Syncthing startup shortcut." -ForegroundColor Green
    }
}

if ($doRemoveGlobalWiring) {
    $globalPlugin = Join-Path $env:USERPROFILE ".gemini\config\plugins\user-profile"
    if (Test-Path $globalPlugin) {
        if ($DryRun) {
            Write-Host "[DRY RUN] Would delete global AI plugin wiring: $globalPlugin" -ForegroundColor Cyan
        } else {
            Remove-Item -Path $globalPlugin -Recurse -Force
            Write-Host "[+] Removed global AI rules/skills wiring: $globalPlugin" -ForegroundColor Green
        }
    } else {
        Write-Host "[i] Global AI plugin directory not present."
    }
}

if ($doRemovePythonTools) {
    foreach ($toolDir in @(
        (Join-Path $env:USERPROFILE ".gemini\tools\.venv"),
        (Join-Path $env:USERPROFILE ".gemini\tools\granola")
    )) {
        if (Test-Path $toolDir) {
            if ($DryRun) {
                Write-Host "[DRY RUN] Would delete: $toolDir" -ForegroundColor Cyan
            } else {
                Remove-Item -Path $toolDir -Recurse -Force
                Write-Host "[+] Removed: $toolDir" -ForegroundColor Green
            }
        }
    }
}

# 5. Delete Vault Folder(s) if Explicitly Confirmed
Write-Header "Step 3 of 4: Vault Folder Cleanup"
if ($doDeleteVault -and $targetVaults.Count -gt 0) {
    foreach ($tv in $targetVaults) {
        if (Test-Path $tv) {
            if ($DryRun) {
                Write-Host "[DRY RUN] Would permanently delete vault folder: $tv" -ForegroundColor Cyan
            } else {
                Remove-Item -Path $tv -Recurse -Force
                Write-Host "[+] Deleted vault folder: $tv" -ForegroundColor Green
            }
        }
    }
} else {
    Write-Host "[+] Vault folder(s) preserved (not deleted)." -ForegroundColor Green
}

# 6. Optional Desktop App Uninstall via winget
Write-Header "Step 4 of 4: Desktop Applications"
if ($doRemoveApps) {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        Write-Host "[!] winget not found. Uninstall apps manually via Windows Settings > Installed apps." -ForegroundColor Yellow
    } else {
        $apps = @(
            @{ Label = "Syncthing";           Flag = "--id";   Value = "Syncthing.Syncthing"; StopProc = "syncthing" },
            @{ Label = "Granola";             Flag = "--name"; Value = "Granola";             StopProc = "Granola" },
            @{ Label = "Google Antigravity";  Flag = "--id";   Value = "Google.Antigravity";  StopProc = "Antigravity" },
            @{ Label = "Obsidian";            Flag = "--id";   Value = "Obsidian.Obsidian";   StopProc = "Obsidian" }
        )
        foreach ($app in $apps) {
            $shouldUninstall = if ($RemoveApps) { $true } else { Ask-YesNo "  Uninstall $($app.Label)?" $false }
            if ($shouldUninstall) {
                if ($DryRun) {
                    Write-Host "[DRY RUN] Would stop '$($app.StopProc)' and run: winget uninstall $($app.Flag) `"$($app.Value)`"" -ForegroundColor Cyan
                } else {
                    Get-Process -Name $app.StopProc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                    Write-Host "[*] Uninstalling $($app.Label)..."
                    try {
                        winget uninstall $app.Flag $app.Value --silent --accept-source-agreements 2>$null | Out-Null
                        Write-Host "[+] Uninstalled $($app.Label) (or it was not installed)." -ForegroundColor Green
                    } catch {
                        Write-Host "[i] Could not auto-uninstall $($app.Label); remove via Windows Settings > Installed apps." -ForegroundColor Yellow
                    }
                }
            }
        }
    }
} else {
    Write-Host "[+] Kept desktop applications installed." -ForegroundColor Green
}

Write-Header "Waypost Notes Uninstall Complete"
if ($DryRun) {
    Write-Host "Dry run finished. Re-run without -DryRun to apply changes." -ForegroundColor Yellow
} else {
    Write-Host "Waypost Notes cleanup finished cleanly." -ForegroundColor Green
}
Write-Host ""
