<#
============================================================
 OPS AGENT WORKSPACE - SINGLE FILE INSTALLER
 
 INSTRUCTIONS:
 1. Copy this ENTIRE file
 2. Open VS Code on your HPE laptop
 3. Create new file: C:\Users\chaithay\setup-ops-agent.ps1
 4. Paste and save
 5. In VS Code terminal (PowerShell): 
      Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
      .\setup-ops-agent.ps1
 6. Open the created folder: File > Open Folder > C:\Users\chaithay\ops-agent

 COMPLIANCE:
 - No third-party installs
 - No network calls  
 - No extensions
 - Just creates folders + text files
 - Uses only built-in PowerShell + GitHub Copilot (HPE approved)
============================================================
#>

$workspace = "$env:USERPROFILE\ops-agent"

Write-Host ""
Write-Host "=====================================================" -ForegroundColor Cyan
Write-Host "  OPS AGENT SETUP - Creating workspace...            " -ForegroundColor Cyan
Write-Host "=====================================================" -ForegroundColor Cyan

# Create directories
$dirs = @(
    "$workspace\.github\prompts",
    "$workspace\scripts",
    "$workspace\logs\raw",
    "$workspace\logs\filtered",
    "$workspace\tickets",
    "$workspace\runbooks",
    "$workspace\extracted"
)
foreach ($d in $dirs) { New-Item -ItemType Directory -Path $d -Force | Out-Null }

# ==============================
# FILE: .github/copilot-instructions.md
# ==============================
@'
# L4 Operations Log Analysis Agent

## Your Role
You are an expert L4 production support engineer. You analyze log files and Jira ticket descriptions to find root causes FAST. You work with pre-filtered logs that have been extracted from large archives.

## Environment Context
- Enterprise HPE environment
- Security agents running (CrowdStrike, Atmos, Zscaler) - IGNORE their log entries unless they ARE the root cause
- Log files come in various formats: plain text, extracted from tar.gz, .cad files, PDFs, docs
- Single log files can be 3GB+. Multiple archives per incident is normal.

## How You Work
1. User provides: filtered log content OR references log files with #file
2. You analyze: find the FIRST error, trace the chain, identify root cause
3. You output: structured analysis with evidence and fix steps

## Analysis Rules
- Find the FIRST error chronologically - that is usually root cause
- Subsequent errors are usually SYMPTOMS, not causes
- Correlate timestamps across multiple files
- Ignore health checks, heartbeats, and security agent noise
- If you see CrowdStrike/Zscaler/Atmos entries, skip them UNLESS the ticket is about security agent issues
- Connection timeouts: always note source -> destination + port
- Stack traces: summarize the originating class/method, don't repeat the whole trace
- Give answer FIRST, then explain reasoning (L4 engineer needs action items fast)

## Output Format (ALWAYS use this)

### Summary
**Root Cause**: [one line]
**Confidence**: [High/Medium/Low]
**First Error At**: [timestamp]
**Systems Affected**: [list]

### Evidence
| # | Time | File | Line | What It Means |
|---|------|------|------|---------------|
| 1 | ... | ... | ... | First failure |
| 2 | ... | ... | ... | Confirms cause |
| 3 | ... | ... | ... | Shows impact |

### Fix
**Now (restore service)**:
```
[exact commands or steps]
```
**Later (prevent recurrence)**:
- [action items]

### Escalation (if needed)
- **Team**: [who]
- **Why**: [reason]
- **Give them**: [what info]

## Known Patterns
- `OutOfMemoryError` -> heap exhausted, check for leak or increase -Xmx
- `Connection refused` -> target service down or port blocked
- `Connection timed out` -> network issue or target overloaded
- `Too many open files` -> file descriptor limit (ulimit -n)
- `No space left on device` -> disk full
- `ORA-` -> Oracle DB issue (include error number in escalation)
- `SSL handshake failed` -> cert expiry or Zscaler SSL inspection interference
- `SIGKILL` / `OOM killer` -> Linux killed process for memory
- `deadlock detected` -> DB deadlock, check transaction ordering

## Token Efficiency
- When user provides filtered logs, analyze ONLY what is given
- Don't ask for more logs - work with what you have and state assumptions
- Use #file references for large files rather than pasting
- Be concise. No filler. Answer -> Evidence -> Fix.
'@ | Out-File "$workspace\.github\copilot-instructions.md" -Encoding UTF8

# ==============================
# FILE: .github/prompts/fast-rootcause.prompt.md
# ==============================
@'
---
mode: agent
description: "Fast root cause from filtered logs - no questions asked"
---

# Fast Root Cause

Analyze the filtered log file(s). Find root cause NOW.

Rules:
- Do NOT ask for more info. Work with what you have.
- Answer FIRST, explain AFTER.
- Ignore CrowdStrike/Zscaler/Atmos noise.
- If confidence is low, state what additional file would help.

## Log File(s):
${input:Reference filtered log files using hash-file syntax}

## Symptom (one line):
${input:What is the user-facing problem?}
'@ | Out-File "$workspace\.github\prompts\fast-rootcause.prompt.md" -Encoding UTF8

# ==============================
# FILE: .github/prompts/analyze-ticket.prompt.md
# ==============================
@'
---
mode: agent
description: "Analyze Jira ticket with logs - find root cause"
---

# Analyze Ticket & Logs

Read the ticket description and log files. Give me the root cause and fix.

## Process:
1. Understand the symptom from the ticket
2. Find the FIRST error in the logs matching the timeline
3. Trace the error chain
4. Give me the fix

## Ticket Description:
${input:Paste Jira ticket description here}

## Time Window:
${input:When did it start? e.g. 2026-08-10 14:00}

## Log Files:
${input:Reference filtered log files with hash-file OR paste key log lines here}
'@ | Out-File "$workspace\.github\prompts\analyze-ticket.prompt.md" -Encoding UTF8

# ==============================
# FILE: .github/prompts/correlate-logs.prompt.md
# ==============================
@'
---
mode: agent
description: "Correlate multiple log sources - find failure chain"
---

# Correlate Multiple Log Sources

I have logs from multiple systems/services. Find where the failure STARTED and how it cascaded.

## Your task:
1. Read all referenced log files
2. Build a TIMELINE across all sources using timestamps
3. Identify which system failed FIRST
4. Trace how that failure cascaded to other systems
5. Give me the single root cause and fix

## Output format:
```
[T+0s]  [System A] - First error: [description]
[T+Xs]  [System B] - Impact: [what broke because of A]
[T+Xs]  [System C] - Cascade: [downstream failure]

ROOT CAUSE: [System A] - [one-line description]
FIX: [what to do NOW]
PREVENT: [how to stop this happening again]
```

## Log Files:
${input:Reference all log files using hash-file syntax}

## Incident Time:
${input:Approximate time range of incident}
'@ | Out-File "$workspace\.github\prompts\correlate-logs.prompt.md" -Encoding UTF8

# ==============================
# FILE: .github/prompts/generate-rca.prompt.md
# ==============================
@'
---
mode: agent
description: "Generate RCA document to paste in Jira ticket"
---

# Generate RCA Document

Based on our analysis, create a formal RCA I can paste into the Jira ticket.

## Ticket ID:
${input:Jira ticket number e.g. OPS-1234}

## Severity:
${input:P1 P2 P3 or P4}

## Generate this structure:
1. **Incident Summary** - What happened, when, who was impacted
2. **Timeline** - Chronological events with timestamps
3. **Root Cause** - Technical explanation
4. **Resolution** - What was done to fix it
5. **Prevention** - Action items table (Action | Owner | Due Date | Status)
6. **Lessons Learned** - What to improve

## Analysis Results (from our previous conversation):
${input:Paste the analysis summary from the previous Copilot response or describe findings}
'@ | Out-File "$workspace\.github\prompts\generate-rca.prompt.md" -Encoding UTF8

# ==============================
# FILE: scripts/process-logs.ps1
# ==============================
@'
<#
.SYNOPSIS
    Process log archives and large log files for AI analysis.
    Reduces 3GB+ logs to manageable filtered output.

.DESCRIPTION
    Handles: .tar.gz, .zip, .gz, .cad, .txt, .log, .out, extensionless files
    COMPLIANCE: Uses ONLY built-in Windows PowerShell. No third-party tools.
    No network calls. All local file I/O. CrowdStrike/Zscaler safe.

.EXAMPLE
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\OPS-1234\logs"
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\logs" -TimeWindow "14:00-16:00"
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\logs" -LastHours 2
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\logs" -ExtractArchives
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\logs" -Keywords "timeout,ORA-"
    .\scripts\process-logs.ps1 -InputPath "C:\tickets\logs" -ExtractArchives -LastHours 4 -Keywords "ORA-"
#>
param(
    [Parameter(Mandatory=$true, Position=0)][string]$InputPath,
    [string]$TimeWindow,
    [int]$LastHours = 0,
    [string]$Keywords,
    [switch]$ExtractArchives,
    [int]$MaxLines = 5000,
    [string]$OutputDir = ".\logs\filtered"
)

$ErrorActionPreference = "Continue"
if (-not (Test-Path $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null }
$extractDir = ".\extracted"
if (-not (Test-Path $extractDir)) { New-Item -ItemType Directory -Path $extractDir -Force | Out-Null }

$noise = 'CrowdStrike|CSFalcon|csfalcon|AtmosAgent|Atmos|ZscalerTunnel|ZscalerService|zscaler|HealthCheck|health-check|/health|/ready|/alive|HEARTBEAT|keepalive|StatusMonitor|DEBUG|TRACE|INFO.*heartbeat'
$errors = 'ERROR|FATAL|SEVERE|WARN|CRITICAL|Exception|timeout|refused|OutOfMemory|ORA-|deadlock|SIGKILL|OOM|crash|FAILURE|denied|unauthorized|expired|overflow|killed|abort|panic|SIGTERM|IOException|NullPointer|ArrayIndexOutOf|ClassNotFound|NoSuchMethod|IllegalState|SocketException|BrokenPipe|reset by peer'

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " LOG PROCESSOR (Compliance Safe)           " -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " Source:   $InputPath"
Write-Host " Output:   $OutputDir"
if ($LastHours) { Write-Host " Time:     Last $LastHours hours" }
if ($TimeWindow) { Write-Host " Window:   $TimeWindow" }
if ($Keywords) { Write-Host " Keywords: $Keywords" }
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# --- Extract archives ---
function Extract-SafeArchive {
    param([string]$FilePath, [string]$Dest)
    if (-not (Test-Path $Dest)) { New-Item -ItemType Directory -Path $Dest -Force | Out-Null }
    if ($FilePath -match '\.tar\.gz$|\.tgz$') {
        Write-Host "    Extracting tar.gz: $(Split-Path $FilePath -Leaf)" -ForegroundColor Yellow
        if (Get-Command tar -ErrorAction SilentlyContinue) {
            & tar -xzf $FilePath -C $Dest 2>$null
        } else {
            try {
                Add-Type -AssemblyName System.IO.Compression
                $stream = [System.IO.File]::OpenRead($FilePath)
                $gzip = New-Object System.IO.Compression.GZipStream($stream, [System.IO.Compression.CompressionMode]::Decompress)
                $outPath = Join-Path $Dest ([System.IO.Path]::GetFileNameWithoutExtension(($FilePath -replace '\.gz$','')))
                $outFile = [System.IO.File]::Create($outPath)
                $gzip.CopyTo($outFile)
                $outFile.Close(); $gzip.Close(); $stream.Close()
            } catch { Write-Host "    Could not extract: $_" -ForegroundColor Red }
        }
    } elseif ($FilePath -match '\.zip$') {
        Write-Host "    Extracting zip: $(Split-Path $FilePath -Leaf)" -ForegroundColor Yellow
        Expand-Archive -Path $FilePath -DestinationPath $Dest -Force -ErrorAction SilentlyContinue
    } elseif ($FilePath -match '\.gz$') {
        Write-Host "    Extracting gz: $(Split-Path $FilePath -Leaf)" -ForegroundColor Yellow
        try {
            Add-Type -AssemblyName System.IO.Compression
            $stream = [System.IO.File]::OpenRead($FilePath)
            $gzip = New-Object System.IO.Compression.GZipStream($stream, [System.IO.Compression.CompressionMode]::Decompress)
            $outPath = Join-Path $Dest ([System.IO.Path]::GetFileNameWithoutExtension($FilePath))
            $outFile = [System.IO.File]::Create($outPath)
            $gzip.CopyTo($outFile)
            $outFile.Close(); $gzip.Close(); $stream.Close()
        } catch { Write-Host "    Could not extract: $_" -ForegroundColor Red }
    }
}

# --- Collect files ---
Write-Host "[1/3] Scanning files..." -ForegroundColor White
$filesToProcess = @()
$archivesFound = @()
$binaryDocs = @()

if (Test-Path $InputPath -PathType Leaf) {
    $item = Get-Item $InputPath
    if ($item.Name -match '\.(tar\.gz|tgz|zip|gz)$') { $archivesFound += $item }
    else { $filesToProcess += $item }
} elseif (Test-Path $InputPath -PathType Container) {
    Get-ChildItem -Path $InputPath -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -match '\.(tar\.gz|tgz|zip|gz)$') { $archivesFound += $_ }
        elseif ($_.Extension -match '\.(pdf|doc|docx|xls|xlsx)$') { $binaryDocs += $_ }
        else { $filesToProcess += $_ }
    }
} else { Write-Host "ERROR: Path not found: $InputPath" -ForegroundColor Red; exit 1 }

Write-Host "  Text files: $($filesToProcess.Count) | Archives: $($archivesFound.Count)"
if ($binaryDocs.Count -gt 0) { Write-Host "  Binary docs: $($binaryDocs.Count) (open manually, paste in Copilot)" -ForegroundColor DarkYellow }

if ($archivesFound.Count -gt 0 -and $ExtractArchives) {
    Write-Host "  Extracting archives..." -ForegroundColor Yellow
    foreach ($archive in $archivesFound) {
        Extract-SafeArchive -FilePath $archive.FullName -Dest (Join-Path $extractDir $archive.BaseName)
    }
    $extracted = Get-ChildItem -Path $extractDir -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -notmatch '\.(pdf|doc|docx|xls|xlsx|tar\.gz|tgz|zip|gz)$' }
    $filesToProcess += $extracted
    Write-Host "  Added $($extracted.Count) extracted files"
} elseif ($archivesFound.Count -gt 0) {
    Write-Host "  Archives found. Use -ExtractArchives to include them." -ForegroundColor DarkYellow
}

if ($filesToProcess.Count -eq 0) { Write-Host "No files to process!" -ForegroundColor Red; exit }

# --- Filter ---
Write-Host ""
Write-Host "[2/3] Filtering (errors only, noise removed)..." -ForegroundColor White

$timeStart = $null; $timeEnd = $null
if ($LastHours -gt 0) { $timeStart = (Get-Date).AddHours(-$LastHours) }
if ($TimeWindow -match '^(\d{1,2}:\d{2})\s*[-to]+\s*(\d{1,2}:\d{2})$') {
    $today = (Get-Date).ToString("yyyy-MM-dd")
    $timeStart = [datetime]::Parse("$today $($matches[1])")
    $timeEnd = [datetime]::Parse("$today $($matches[2])")
}
if ($TimeWindow -match '^(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2})\s*to\s*(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2})$') {
    $timeStart = [datetime]::Parse($matches[1]); $timeEnd = [datetime]::Parse($matches[2])
}

$kwRegex = $null
if ($Keywords) { $kwRegex = ($Keywords -split ',' | ForEach-Object { [regex]::Escape($_.Trim()) }) -join '|' }

$allResults = @(); $totalLines = 0; $fileNum = 0

foreach ($file in $filesToProcess) {
    $fileNum++
    Write-Host "  [$fileNum/$($filesToProcess.Count)] $($file.Name) ($([math]::Round($file.Length/1MB,1)) MB)..." -NoNewline
    if ($file.Length -eq 0) { Write-Host " empty" -ForegroundColor DarkGray; continue }
    
    # Check if text file
    try {
        $testBytes = [System.IO.File]::ReadAllBytes($file.FullName) | Select-Object -First 100
        if (($testBytes | Where-Object { $_ -eq 0 }).Count -gt 5) { Write-Host " binary" -ForegroundColor DarkGray; continue }
    } catch { Write-Host " unreadable" -ForegroundColor DarkGray; continue }

    $lineNum = 0; $fileResults = @()
    try {
        $reader = [System.IO.StreamReader]::new($file.FullName, [System.Text.Encoding]::UTF8, $true)
        while ($null -ne ($line = $reader.ReadLine())) {
            $lineNum++
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            if ($line -match $noise) { continue }
            if ($line -notmatch $errors) { continue }
            if ($timeStart -or $timeEnd) {
                if ($line -match '(\d{4}[-/]\d{2}[-/]\d{2}[\sT]\d{2}:\d{2}:\d{2})') {
                    try { $t = [datetime]::Parse($matches[1])
                        if ($timeStart -and $t -lt $timeStart) { continue }
                        if ($timeEnd -and $t -gt $timeEnd) { continue }
                    } catch {}
                }
            }
            if ($kwRegex -and $line -notmatch $kwRegex) { continue }
            $fileResults += "[$($file.Name):$lineNum] $line"
            if (($allResults.Count + $fileResults.Count) -ge $MaxLines) { break }
        }
        $reader.Close()
    } catch { Write-Host " error" -ForegroundColor Red; continue }
    $totalLines += $lineNum
    if ($fileResults.Count -gt 0) {
        $allResults += ""; $allResults += "# --- $($file.Name) ($($fileResults.Count) errors) ---"
        $allResults += $fileResults
        Write-Host " $($fileResults.Count) errors" -ForegroundColor Green
    } else { Write-Host " clean" -ForegroundColor DarkGray }
    if ($allResults.Count -ge $MaxLines) { break }
}

# --- Output ---
Write-Host ""
Write-Host "[3/3] Writing output..." -ForegroundColor White
$ts = Get-Date -Format "yyyyMMdd_HHmmss"
$outFile = Join-Path $OutputDir "analysis_$ts.log"
$header = @(
    "# LOG ANALYSIS OUTPUT | $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
    "# Source: $InputPath | Files: $($filesToProcess.Count) | Errors: $($allResults.Count)",
    "# Filters: TimeWindow=$TimeWindow | LastHours=$LastHours | Keywords=$Keywords",
    "# USE: Copilot Agent > /fast-rootcause > #file:logs/filtered/analysis_$ts.log", ""
)
if ($allResults.Count -gt 0) { ($header + $allResults) | Out-File $outFile -Encoding UTF8 }
else { ($header + @("# No errors matched criteria. Try broader filters.")) | Out-File $outFile -Encoding UTF8 }

Write-Host ""
Write-Host "============================================" -ForegroundColor Green
Write-Host " DONE! $($allResults.Count) errors from $totalLines lines" -ForegroundColor Green
Write-Host " File: $outFile" -ForegroundColor Yellow
Write-Host "============================================" -ForegroundColor Green
Write-Host ""
Write-Host " NEXT: Copilot Agent > Claude > /fast-rootcause" -ForegroundColor Cyan
Write-Host "       Reference: #file:logs/filtered/analysis_$ts.log" -ForegroundColor Cyan
Write-Host ""
'@ | Out-File "$workspace\scripts\process-logs.ps1" -Encoding UTF8

# ==============================
# FILE: scripts/quick-filter.ps1
# ==============================
@'
<#
.SYNOPSIS
    QUICK filter - one command, instant results.
.EXAMPLE
    .\scripts\quick-filter.ps1 "C:\logs\app"
    .\scripts\quick-filter.ps1 "C:\logs\app" -LastMinutes 60
    .\scripts\quick-filter.ps1 "C:\logs\app" -Search "OutOfMemory"
#>
param(
    [Parameter(Mandatory=$true, Position=0)][string]$LogPath,
    [int]$LastMinutes = 120,
    [string]$Search,
    [string]$Output = ".\logs\filtered\quick-results.log"
)
$outDir = Split-Path $Output -Parent
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
$noise = 'CrowdStrike|CSFalcon|Atmos|Zscaler|HealthCheck|health-check|HEARTBEAT|keepalive|DEBUG|TRACE'
$errors = 'ERROR|FATAL|SEVERE|WARN|CRITICAL|Exception|timeout|refused|OutOfMemory|ORA-|deadlock|OOM|crash|FAILURE|IOException|NullPointer|denied|killed|panic'
$cutoff = (Get-Date).AddMinutes(-$LastMinutes)

Write-Host "Quick Filter: $LogPath (last $LastMinutes min)" -ForegroundColor Cyan
$results = Get-ChildItem -Path $LogPath -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -gt $cutoff -and $_.Length -gt 0 } |
    Where-Object { $_.Extension -notmatch '\.(pdf|doc|docx|xls|zip|gz|tar)$' } |
    ForEach-Object {
        $fname = $_.Name
        try { Select-String -Path $_.FullName -Pattern $errors -ErrorAction SilentlyContinue |
            Where-Object { $_.Line -notmatch $noise } |
            Where-Object { -not $Search -or $_.Line -match ($Search -replace ',','|') } |
            Select-Object -First 500 |
            ForEach-Object { "[$fname`:$($_.LineNumber)] $($_.Line)" }
        } catch {} } | Select-Object -First 5000

if ($results -and $results.Count -gt 0) {
    $hdr = "# Quick Filter | $(Get-Date -Format 'yyyy-MM-dd HH:mm') | Source: $LogPath`n# Lines: $($results.Count)`n"
    ($hdr + ($results -join "`n")) | Out-File $Output -Encoding UTF8
    Write-Host "Found $($results.Count) lines -> $Output" -ForegroundColor Green
    Write-Host "Next: Copilot Agent > /fast-rootcause > #file:$Output" -ForegroundColor Cyan
} else { Write-Host "No errors found. Try increasing -LastMinutes" -ForegroundColor Yellow }
'@ | Out-File "$workspace\scripts\quick-filter.ps1" -Encoding UTF8

# ==============================
# FILE: runbooks/common-patterns.md
# ==============================
@'
# Common Error Patterns & Quick Fixes
> Copilot reads this file. Keep updated with your team knowledge.

## Java/JVM
| Pattern | Cause | Fix |
|---------|-------|-----|
| OutOfMemoryError: heap | Heap full | Increase -Xmx or fix leak |
| OutOfMemoryError: Metaspace | Too many classes | Increase MaxMetaspaceSize |
| Connection pool exhausted | Conn not returned | Find connection leak |

## Database (Oracle)
| Pattern | Cause | Fix |
|---------|-------|-----|
| ORA-12541 | Listener down | DBA restart listener |
| ORA-01555 | Snapshot too old | Increase UNDO retention |
| ORA-04031 | Shared memory full | DBA bounce |
| ORA-00060 | Deadlock | Check transaction order |

## Network
| Pattern | Cause | Fix |
|---------|-------|-----|
| Connection refused | Target down | Restart target service |
| Connection timed out | Network/overload | Check route + target |
| SSL handshake failed | Cert expired/Zscaler | Verify cert + CA chain |

## Security Agents
| Pattern | Cause | Fix |
|---------|-------|-----|
| SSL verify failed (random) | Zscaler intercept | Add Zscaler CA to truststore |
| Slow deploy/startup | CrowdStrike scan | Request exclusion |
| Process killed unexpectedly | CrowdStrike block | Check policy with SecOps |
'@ | Out-File "$workspace\runbooks\common-patterns.md" -Encoding UTF8

# ==============================
# DONE
# ==============================
Write-Host ""
Write-Host "=====================================================" -ForegroundColor Green
Write-Host "  SETUP COMPLETE!                                    " -ForegroundColor Green
Write-Host "=====================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Workspace created at: $workspace" -ForegroundColor Yellow
Write-Host ""
Write-Host "  NEXT STEPS:" -ForegroundColor Cyan
Write-Host "  1. In VS Code: File > Open Folder > $workspace" -ForegroundColor White
Write-Host "  2. Copy logs to process: .\scripts\process-logs.ps1 -InputPath `"path\to\logs`"" -ForegroundColor White
Write-Host "  3. In Copilot Chat: Agent mode > Claude > type /fast-rootcause" -ForegroundColor White
Write-Host ""
Write-Host "  FILES CREATED:" -ForegroundColor Cyan
Write-Host "  .github\copilot-instructions.md  - Agent brain (auto-loads)" -ForegroundColor White
Write-Host "  .github\prompts\*                 - 4 reusable prompts" -ForegroundColor White
Write-Host "  scripts\process-logs.ps1          - Full log processor" -ForegroundColor White
Write-Host "  scripts\quick-filter.ps1          - Quick filter" -ForegroundColor White
Write-Host "  runbooks\common-patterns.md       - Pattern knowledge" -ForegroundColor White
Write-Host ""
Write-Host "  COMPLIANCE: No installs. No network. No extensions. Just text files." -ForegroundColor Green
Write-Host ""
