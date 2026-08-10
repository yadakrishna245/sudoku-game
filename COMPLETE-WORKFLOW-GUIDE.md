# COMPLETE WORKFLOW GUIDE
## From Jira Ticket → Root Cause → RCA (Step by Step)

---

## YOUR WORKFLOW (How it works end to end)

```
TICKET COMES IN
     |
     v
[1] Create folder: C:\Documents\ticket-77\
     |
     v
[2] Create description.md file with ticket details
     |
     v
[3] Open folder in VS Code: File > Open Folder > ticket-77
     |
     v
[4] Run script in terminal — it reads description.md
     |
     v
[5] Script SUGGESTS which logs/folders to download from SFTP/HTTPS server
     |
     v
[6] You download those log archives into ticket-77\logs\
     |
     v
[7] Run script again — it extracts tar.gz/zip, filters, analyzes
     |
     v
[8] Copilot Agent reads filtered output + description → gives ROOT CAUSE
     |
     v
[9] Ask Copilot for RCA → it writes Jira comment + full RCA document
     |
     v
DONE - Paste in Jira, close ticket
```

---

## DETAILED STEPS

### STEP 1: Create Ticket Folder

When ticket comes in, create folder in Documents:
```
C:\Documents\ticket-77\
```

### STEP 2: Create description.md

Inside that folder, create a file called `description.md`:
```
C:\Documents\ticket-77\description.md
```

Write the Jira ticket info in it like this:
```markdown
# Ticket: INC-77
## Summary: Payment API returning 500 errors for EU users
## Severity: P2
## Reported: 2026-08-10 14:30
## Affected System: payment-gateway-eu

## Description:
Since 14:30 today, EU users are getting 500 errors when trying to make payments.
US region is working fine. No deployments happened today.
Error started appearing after database maintenance window.

## What we know:
- EU payment gateway pod is restarting every 10 minutes
- Database team did maintenance at 13:00-14:00
- No config changes today

## Suspected components:
- payment-gateway service
- oracle-db-eu
- connection pool
```

### STEP 3: Open in VS Code

```
VS Code > File > Open Folder > C:\Documents\ticket-77
```

### STEP 4: Run the Setup (First time only)

First time only, run the setup to get the copilot instructions:
```powershell
# In VS Code terminal (one-time setup)
# This creates .github folder with copilot instructions inside your ticket folder
.\setup-ticket.ps1
```

### STEP 5: Script Reads Description & Suggests Logs

After setup, in Copilot Agent mode (Claude), type:
```
Read #file:description.md and tell me:
1. What log files/folders should I download from the server?
2. Which systems are likely involved?
3. What time window should I focus on?
```

Copilot will respond something like:
```
Based on the ticket, download these logs:
1. /var/log/payment-gateway/  (time: 13:00-15:00)
2. /var/log/oracle/alert_eu.log
3. /var/log/payment-gateway/connection-pool/

Focus on: 13:00-14:30 (DB maintenance to error start)
Look for: connection errors, ORA- errors, pool exhaustion
```

### STEP 6: Download Logs

Download the suggested logs from SFTP/HTTPS server into:
```
C:\Documents\ticket-77\logs\
```

So your folder now looks like:
```
ticket-77\
├── description.md
├── logs\
│   ├── payment-gateway-2026-08-10.tar.gz
│   ├── oracle-alert-eu.log.gz
│   └── connection-pool-logs.zip
```

### STEP 7: Run Process Script

In VS Code terminal:
```powershell
.\scripts\process-logs.ps1 -InputPath ".\logs" -ExtractArchives -TimeWindow "13:00-15:00"
```

Output appears at: `.\logs\filtered\analysis_XXXX.log`

### STEP 8: Get Root Cause

In Copilot Agent mode, type:
```
/fast-rootcause
```
Or manually:
```
Read #file:description.md for context.
Now analyze #file:logs/filtered/analysis_20260810_150000.log
Find the root cause. What broke and why?
```

Copilot gives you the root cause with evidence.

### STEP 9: Get RCA

Type:
```
/generate-rca
```
Or:
```
Based on the analysis above, write me:
1. A Jira ticket COMMENT (short, for the ticket comments section)
2. A full RCA document (for attaching to the ticket)
Include timeline, root cause, fix steps, and prevention actions.
```

### STEP 10: Done!

Copy-paste the RCA into Jira. Close ticket. Move to next one.

---

## THAT'S IT. Your 3-4 day process becomes 15-30 minutes.
