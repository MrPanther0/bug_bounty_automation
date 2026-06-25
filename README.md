# Bug Bounty Automation Framework

A modular, automated bug bounty pipeline inspired by the ghostx86 blueprint.
Covers subdomain enumeration → live host validation → vulnerability scanning → HTML reports → Discord notifications.

---

## Scripts Overview

| Script | Purpose |
|---|---|
| `setup.sh` | One-time install of all tools (Go, subfinder, httpx, nuclei, amass, etc.) |
| `hunt.sh` | Main orchestrator — runs the full pipeline for one target |
| `batch.sh` | Runs `hunt.sh` against every domain in a targets file |
| `report.sh` | Generates TXT + HTML reports (called automatically by hunt.sh) |
| `schedule.sh` | Adds/removes a daily cron job for hands-free automation |

---

## Quick Start

### 1. Install tools (once, on a fresh VPS)
```bash
sudo ./setup.sh
```

### 2. Hunt a single target
```bash
./hunt.sh -d example.com
```

### 3. Hunt with Discord notifications
```bash
./hunt.sh -d example.com -w https://discord.com/api/webhooks/YOUR_ID/YOUR_TOKEN
```

### 4. Hunt multiple targets
```bash
# Edit targets.txt with your in-scope domains, then:
./batch.sh targets.txt
# Or with notifications:
./batch.sh targets.txt -w https://discord.com/api/webhooks/YOUR_ID/YOUR_TOKEN
```

### 5. Schedule daily automated hunts (2 AM)
```bash
./schedule.sh add targets.txt https://discord.com/api/webhooks/YOUR_ID/YOUR_TOKEN
./schedule.sh status    # check it's active
./schedule.sh remove    # stop automation
```

---

## hunt.sh Options

```
-d  <domain>      Target domain (required)
-o  <dir>         Output directory (default: ./results)
-t  <threads>     Thread count (default: 50)
-s  <severities>  Nuclei severities: low,medium,high,critical
-w  <webhook>     Discord webhook URL
--skip-recon      Skip subdomain enumeration (use existing data)
--skip-scan       Skip Nuclei scan (recon only)
```

**Examples:**
```bash
# Only high and critical findings
./hunt.sh -d example.com -s high,critical

# Skip recon, re-scan existing subdomains
./hunt.sh -d example.com --skip-recon

# Custom output directory
./hunt.sh -d example.com -o ~/my-results
```

---

## Output Structure

```
results/
└── example.com/
    └── 20250101_020000/
        ├── recon/
        │   ├── subfinder.txt       # Subfinder subdomains
        │   ├── amass.txt           # Amass subdomains
        │   ├── all_subdomains.txt  # Merged & deduplicated
        │   ├── live_hosts.txt      # HTTPX output (status, title, tech)
        │   └── live_plain.txt      # URLs only (Nuclei input)
        ├── scan/
        │   ├── nuclei_results.txt  # Raw Nuclei findings
        │   └── nuclei_results.json # JSON (for report parsing)
        ├── reports/
        │   ├── summary.txt         # Plain text summary
        │   └── summary.html        # Visual HTML report ← open this
        └── hunt.log                # Full run log
```

---

## Tips

- **Start small**: test on one target, validate the output, then scale with `batch.sh`
- **Validate every finding manually** in Burp Suite before reporting — Nuclei has false positives
- **Custom templates**: drop `.yaml` files in `~/nuclei-templates/` for target-specific checks
- **Rate limits**: lower threads (`-t 20`) if a target seems to be blocking you
- **Report format**: follow HackerOne/Bugcrowd templates — include PoC, steps to reproduce, impact

---

## Recommended VPS Setup

- DigitalOcean or AWS Lightsail, Ubuntu 22.04, 2 vCPU / 4 GB RAM
- ~$12/month — well worth it for 24/7 automation

---

## Legal Notice

Only run this against programs you are **explicitly authorised** to test (HackerOne, Bugcrowd, Intigriti public programs, or private invites). Unauthorised scanning is illegal.
