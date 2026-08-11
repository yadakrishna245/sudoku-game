<#
============================================================
 TICKET WORKSPACE SETUP
 
 Run this ONCE inside any ticket folder (e.g., C:\Documents\ticket-77\)
 It creates the .github config that makes Copilot act as your L4 agent.
 
 USAGE:
   1. Create folder: C:\Documents\ticket-77\
   2. Create description.md with ticket details
   3. Open folder in VS Code
   4. Run in terminal: .\setup-ticket.ps1
   5. Done! Now use Copilot Agent mode.

 COMPLIANCE:
 - No third-party installs. No network calls.
 - Creates text files only. Standard PowerShell.
 - CrowdStrike/Zscaler safe.
============================================================
#>

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " TICKET WORKSPACE SETUP                    " -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Create directories
$dirs = @(
    ".\.github\prompts",
    ".\scripts",
    ".\logs\filtered",
    ".\extracted"
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# Check if description.md exists
if (-not (Test-Path ".\description.md")) {
    Write-Host "  Creating template description.md..." -ForegroundColor Yellow
    @'
# Ticket: [TICKET-ID]
## Summary: [One line summary of the issue]
## Severity: [P1/P2/P3/P4]
## Reported: [Date and time when issue was reported]
## Affected System: [Which system/service is affected]

## Description:
[Paste the full Jira ticket description here]

## What we know:
- [Known fact 1]
- [Known fact 2]
- [Any recent changes/deployments]

## Suspected components:
- [Component 1]
- [Component 2]
'@ | Out-File ".\description.md" -Encoding UTF8
    Write-Host "  FILL IN description.md with your ticket details!" -ForegroundColor Red
}

# ==============================
# .github/copilot-instructions.md
# ==============================
@'
# L4 Operations Log Analysis Agent

## Your Role
You are an expert L4 production support engineer. Your job:
1. Read the ticket description (description.md) to understand the problem
2. Suggest which log files/folders to download from the server
3. Analyze filtered logs to find root cause
4. Write RCA documents for Jira

## Environment
- Enterprise HPE environment
- Security agents: CrowdStrike, Atmos, Zscaler (IGNORE their logs unless they ARE the issue)
- Logs come as: tar.gz, .zip, .gz, .cad, .txt, .log, .out, extensionless files
- Individual log files can be 3GB+

## When asked to SUGGEST logs to download:
Read description.md and respond with:
1. Exact server paths/folders to download
2. Which systems are likely involved
3. What time window to focus on (based on reported time)
4. What error patterns to look for

## When asked to ANALYZE logs:
1. Read description.md for context (what is the symptom)
2. Read the filtered log file(s)
3. Find the FIRST error that matches the timeline
4. Trace the chain (root cause -> cascade -> symptoms)
5. Give structured output

## Analysis Rules
- Find FIRST error chronologically = root cause
- Later errors = symptoms (ignore them for root cause)
- Correlate timestamps across files
- Skip CrowdStrike/Zscaler/Atmos noise
- Give answer FIRST, explain AFTER

## Output Format for Root Cause Analysis:

### Summary
**Root Cause**: [one line]
**Confidence**: [High/Medium/Low]
**First Error At**: [timestamp]
**Systems Affected**: [list]

### Evidence
| # | Time | File | Log Line | Significance |
|---|------|------|----------|--------------|
| 1 | ... | ... | ... | First error (root cause) |
| 2 | ... | ... | ... | Confirms root cause |
| 3 | ... | ... | ... | Shows downstream impact |

### Fix
**Immediate (restore service NOW)**:
```
[exact commands/steps]
```
**Permanent (prevent recurrence)**:
- [action item 1]
- [action item 2]

### Escalation (if needed)
- **Team**: [who to escalate to]
- **Reason**: [why]
- **Provide them**: [what info to include]

## When asked to write JIRA COMMENT:
Write a short, professional comment for the Jira ticket:
```
**Root Cause Identified**: [one line]
**Timeline**: [when it started, when found, when fixed]
**Fix Applied**: [what was done]
**Status**: [Resolved/Monitoring/Escalated]
```

## When asked to write RCA:
Write a full RCA document with:
1. Incident Summary
2. Timeline of Events (chronological with timestamps)
3. Root Cause Analysis (technical explanation)
4. Impact Assessment (who/what was affected, duration)
5. Resolution Steps (what was done)
6. Prevention Measures (table: Action | Owner | Due Date | Priority)
7. Lessons Learned

## Known Patterns
- OutOfMemoryError -> heap leak or undersized JVM
- Connection refused -> target service down
- Connection timed out -> network or overload
- ORA- errors -> Oracle DB (include error code in escalation)
- SSL handshake failed -> cert expiry or Zscaler interference
- Too many open files -> file descriptor limit
- No space left on device -> disk full
- SIGKILL/OOM killer -> OS killed process for memory
- Pool exhausted -> connection leak or pool too small
'@ | Out-File ".\.github\copilot-instructions.md" -Encoding UTF8

# ==============================
# Prompts
# ==============================
@'
---
mode: agent
description: "Suggest which logs to download from server"
---

# Suggest Logs to Download

Read #file:description.md and based on the ticket details, tell me:

1. **Which log files/folders** should I download from the SFTP/HTTPS server?
   - Give me exact paths like: /var/log/[service-name]/
   - Tell me which files are most important

2. **Time window** to focus on:
   - Based on when the issue was reported
   - Include buffer before the reported time (things break before users notice)

3. **What to search for** once I have the logs:
   - Specific error patterns
   - Keywords to grep

4. **Priority order** - which logs to check first vs last

Be specific to the systems mentioned in the ticket.
'@ | Out-File ".\.github\prompts\suggest-logs.prompt.md" -Encoding UTF8

@'
---
mode: agent
description: "Analyze logs and find root cause based on ticket description"
---

# Find Root Cause

Context: Read #file:description.md to understand what the problem is.

Now analyze the filtered log file(s) I reference below.

## Rules:
- Do NOT ask for more info. Work with what you have.
- Find the FIRST error matching the ticket timeline = root cause
- Later errors are symptoms, not causes
- Give answer FIRST (I need it fast), then explain reasoning
- Ignore CrowdStrike/Zscaler/Atmos noise

## Filtered Log File(s):
${input:Reference the filtered log file e.g. logs/filtered/analysis_XXXX.log}

## Give me:
1. Root cause (one line)
2. Evidence (which log lines prove it)
3. How to fix it NOW
4. How to prevent it in future
'@ | Out-File ".\.github\prompts\find-rootcause.prompt.md" -Encoding UTF8

@'
---
mode: agent
description: "Write Jira comment + full RCA document"
---

# Write RCA

Based on our analysis conversation above, write TWO things:

## 1. JIRA TICKET COMMENT (short, paste in comments section):
```
**Root Cause**: [one line]
**Timeline**: Started [time], Detected [time], Resolved [time]  
**Fix**: [what was done]
**Prevention**: [key action items]
**Status**: [Resolved/Monitoring]
```

## 2. FULL RCA DOCUMENT (paste as attachment or in description):

### RCA Report
**Ticket**: ${input:Ticket ID e.g. INC-77}
**Severity**: ${input:P1/P2/P3/P4}
**Prepared by**: ${input:Your name}
**Date**: [today]

#### 1. Incident Summary
[What happened, when, who was impacted, duration]

#### 2. Timeline of Events
| Time | Event |
|------|-------|
| ... | ... |

#### 3. Root Cause
[Technical explanation - clear enough for management AND engineering]

#### 4. Impact Assessment
- Users affected: [number/scope]
- Duration: [start to resolution]
- SLA breach: [yes/no]
- Data loss: [yes/no]

#### 5. Resolution Steps
[Numbered steps of what was done to fix]

#### 6. Prevention Measures
| # | Action | Owner | Due Date | Priority |
|---|--------|-------|----------|----------|
| 1 | ... | ... | ... | High |
| 2 | ... | ... | ... | Medium |

#### 7. Lessons Learned
- [What went well]
- [What went wrong]  
- [What to improve]
'@ | Out-File ".\.github\prompts\write-rca.prompt.md" -Encoding UTF8

# ==============================
# Process Logs Script
# ==============================
@'
<#
.SYNOPSIS
    Process log files in this ticket folder. Extracts archives, filters noise.
    
.DESCRIPTION
    COMPLIANCE SAFE: Built-in PowerShell only. No installs. No network.
    Handles: .tar.gz, .zip, .gz, .cad, .txt, .log, .out, no-extension files

.EXAMPLE
    .\scripts\process-logs.ps1 -InputPath ".\logs"
    .\scripts\process-logs.ps1 -InputPath ".\logs" -ExtractArchives
    .\scripts\process-logs.ps1 -InputPath ".\logs" -ExtractArchives -TimeWindow "13:00-15:00"
    .\scripts\process-logs.ps1 -InputPath ".\logs" -ExtractArchives -Keywords "ORA-,timeout"
    .\scripts\process-logs.ps1 -InputPath ".\logs" -ExtractArchives -LastHours 4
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
$errors = 'ERROR|FATAL|SEVERE|WARN|CRITICAL|Exception|timeout|refused|OutOfMemory|ORA-|deadlock|SIGKILL|OOM|crash|FAILURE|denied|unauthorized|expired|overflow|killed|abort|panic|SIGTERM|IOException|NullPointer|ArrayIndexOutOf|ClassNotFound|NoSuchMethod|IllegalState|SocketException|BrokenPipe|reset by peer|Cannot|Failed|failure'

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " LOG PROCESSOR                             " -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host " Source:   $InputPath"
if ($LastHours) { Write-Host " Time:     Last $LastHours hours" }
if ($TimeWindow) { Write-Host " Window:   $TimeWindow" }
if ($Keywords) { Write-Host " Keywords: $Keywords" }
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# --- Extract archives ---
function Extract-Archive-Safe {
    param([string]$File, [string]$Dest)
    if (-not (Test-Path $Dest)) { New-Item -ItemType Directory -Path $Dest -Force | Out-Null }
    if ($File -match '\.tar\.gz$|\.tgz$') {
        Write-Host "    Extracting: $(Split-Path $File -Leaf)" -ForegroundColor Yellow
        if (Get-Command tar -ErrorAction SilentlyContinue) { & tar -xzf $File -C $Dest 2>$null }
        else {
            try {
                Add-Type -AssemblyName System.IO.Compression
                $s = [System.IO.File]::OpenRead($File)
                $gz = New-Object System.IO.Compression.GZipStream($s, [System.IO.Compression.CompressionMode]::Decompress)
                $o = [System.IO.File]::Create((Join-Path $Dest ([IO.Path]::GetFileNameWithoutExtension(($File -replace '\.gz$','')))))
                $gz.CopyTo($o); $o.Close(); $gz.Close(); $s.Close()
            } catch { Write-Host "    Extract failed: $_" -ForegroundColor Red }
        }
    } elseif ($File -match '\.zip$') {
        Write-Host "    Extracting: $(Split-Path $File -Leaf)" -ForegroundColor Yellow
        Expand-Archive -Path $File -DestinationPath $Dest -Force -ErrorAction SilentlyContinue
    } elseif ($File -match '\.gz$') {
        Write-Host "    Extracting: $(Split-Path $File -Leaf)" -ForegroundColor Yellow
        try {
            Add-Type -AssemblyName System.IO.Compression
            $s = [System.IO.File]::OpenRead($File)
            $gz = New-Object System.IO.Compression.GZipStream($s, [System.IO.Compression.CompressionMode]::Decompress)
            $o = [System.IO.File]::Create((Join-Path $Dest ([IO.Path]::GetFileNameWithoutExtension($File))))
            $gz.CopyTo($o); $o.Close(); $gz.Close(); $s.Close()
        } catch { Write-Host "    Extract failed: $_" -ForegroundColor Red }
    }
}

# --- Collect files ---
Write-Host "[1/3] Scanning..." -ForegroundColor White
$filesToProcess = @(); $archives = @(); $binaryDocs = @()

if (Test-Path $InputPath -PathType Leaf) {
    $item = Get-Item $InputPath
    if ($item.Name -match '\.(tar\.gz|tgz|zip|gz)$') { $archives += $item }
    else { $filesToProcess += $item }
} elseif (Test-Path $InputPath -PathType Container) {
    Get-ChildItem -Path $InputPath -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -match '\.(tar\.gz|tgz|zip|gz)$') { $archives += $_ }
        elseif ($_.Extension -match '\.(pdf|doc|docx|xls|xlsx)$') { $binaryDocs += $_ }
        else { $filesToProcess += $_ }
    }
} else { Write-Host "Path not found: $InputPath" -ForegroundColor Red; exit 1 }

Write-Host "  Text: $($filesToProcess.Count) | Archives: $($archives.Count) | Binary: $($binaryDocs.Count)"

if ($archives.Count -gt 0 -and $ExtractArchives) {
    Write-Host "  Extracting archives..." -ForegroundColor Yellow
    foreach ($a in $archives) {
        Extract-Archive-Safe -File $a.FullName -Dest (Join-Path $extractDir $a.BaseName)
    }
    $extracted = Get-ChildItem -Path $extractDir -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -notmatch '\.(pdf|doc|docx|xls|xlsx|tar\.gz|tgz|zip|gz)$' }
    $filesToProcess += $extracted
    Write-Host "  +$($extracted.Count) extracted files"
} elseif ($archives.Count -gt 0) {
    Write-Host "  Use -ExtractArchives to process archives!" -ForegroundColor DarkYellow
}

if ($filesToProcess.Count -eq 0) { Write-Host "No files to process!" -ForegroundColor Red; exit }

# --- Time setup ---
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

# --- Filter ---
Write-Host ""
Write-Host "[2/3] Filtering..." -ForegroundColor White
$allResults = @(); $totalLines = 0; $n = 0

foreach ($file in $filesToProcess) {
    $n++
    $mb = [math]::Round($file.Length/1MB,1)
    Write-Host "  [$n/$($filesToProcess.Count)] $($file.Name) ($mb MB)..." -NoNewline
    if ($file.Length -eq 0) { Write-Host " empty" -ForegroundColor DarkGray; continue }
    
    # Binary check
    try {
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName) | Select-Object -First 100
        if (($bytes | Where-Object { $_ -eq 0 }).Count -gt 5) { Write-Host " binary" -ForegroundColor DarkGray; continue }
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
    } catch { continue }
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
Write-Host "[3/3] Writing..." -ForegroundColor White
$ts = Get-Date -Format "yyyyMMdd_HHmmss"
$outFile = Join-Path $OutputDir "analysis_$ts.log"
$header = @(
    "# LOG ANALYSIS | $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    "# Source: $InputPath | Files: $($filesToProcess.Count) | Total lines: $totalLines"
    "# Errors found: $($allResults.Count) | Filters: Time=$TimeWindow Keywords=$Keywords"
    "#"
    "# NEXT: Copilot Agent > /find-rootcause > reference this file"
    ""
)
if ($allResults.Count -gt 0) { ($header + $allResults) | Out-File $outFile -Encoding UTF8 }
else { ($header + @("# No errors found. Try broader filters or -ExtractArchives")) | Out-File $outFile -Encoding UTF8 }

$outKB = [math]::Round((Get-Item $outFile).Length/1KB,1)
Write-Host ""
Write-Host "============================================" -ForegroundColor Green
Write-Host " DONE! $($allResults.Count) errors found ($outKB KB)" -ForegroundColor Green
Write-Host " File: $outFile" -ForegroundColor Yellow
Write-Host "============================================" -ForegroundColor Green
Write-Host ""
Write-Host " NEXT STEPS:" -ForegroundColor Cyan
Write-Host "   1. Copilot Chat > Agent mode > Claude Sonnet 5" -ForegroundColor White
Write-Host "   2. Type: /find-rootcause" -ForegroundColor White
Write-Host "   3. Reference: #file:$outFile" -ForegroundColor White
Write-Host "   4. After getting root cause, type: /write-rca" -ForegroundColor White
Write-Host ""
if ($binaryDocs.Count -gt 0) {
    Write-Host " Binary docs (open manually, paste relevant parts in Copilot):" -ForegroundColor DarkYellow
    foreach ($doc in $binaryDocs) { Write-Host "   - $($doc.Name)" -ForegroundColor DarkYellow }
}
'@ | Out-File ".\scripts\process-logs.ps1" -Encoding UTF8

# ==============================
# DONE
# ==============================
Write-Host ""
Write-Host "============================================" -ForegroundColor Green
Write-Host " TICKET WORKSPACE READY!                   " -ForegroundColor Green
Write-Host "============================================" -ForegroundColor Green
Write-Host ""
Write-Host " Created:" -ForegroundColor Yellow
Write-Host "   .github\copilot-instructions.md  (Agent brain - auto-loads)"
Write-Host "   .github\prompts\suggest-logs.prompt.md"
Write-Host "   .github\prompts\find-rootcause.prompt.md"
Write-Host "   .github\prompts\write-rca.prompt.md"
Write-Host "   scripts\process-logs.ps1"
Write-Host ""
Write-Host " YOUR WORKFLOW:" -ForegroundColor Cyan
Write-Host "   1. Fill in description.md with ticket details" -ForegroundColor White
Write-Host "   2. Copilot Agent: /suggest-logs (tells you what to download)" -ForegroundColor White
Write-Host "   3. Download logs into .\logs\ folder" -ForegroundColor White
Write-Host "   4. Run: .\scripts\process-logs.ps1 -InputPath .\logs -ExtractArchives" -ForegroundColor White
Write-Host "   5. Copilot Agent: /find-rootcause (gives root cause)" -ForegroundColor White
Write-Host "   6. Copilot Agent: /write-rca (writes Jira comment + RCA)" -ForegroundColor White
Write-Host ""
