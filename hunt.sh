#!/usr/bin/env bash
# ============================================================
#  hunt.sh — Bug Bounty Automation Orchestrator
#  Usage:  ./hunt.sh -d target.com [OPTIONS]
# ============================================================

set -euo pipefail

# ── Colours ─────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

# ── Defaults ────────────────────────────────────────────────
TARGET=""
OUTPUT_BASE="./results"
SKIP_RECON=false
SKIP_SCAN=false
THREADS=50
NOTIFY=false
DISCORD_WEBHOOK=""
SEVERITY="medium,high,critical"

# ── Banner ──────────────────────────────────────────────────
banner() {
cat << 'EOF'
  ██████╗ ██╗   ██╗ ██████╗     ██╗  ██╗██╗   ██╗███╗   ██╗████████╗
  ██╔══██╗██║   ██║██╔════╝     ██║  ██║██║   ██║████╗  ██║╚══██╔══╝
  ██████╔╝██║   ██║██║  ███╗    ███████║██║   ██║██╔██╗ ██║   ██║
  ██╔══██╗██║   ██║██║   ██║    ██╔══██║██║   ██║██║╚██╗██║   ██║
  ██████╔╝╚██████╔╝╚██████╔╝    ██║  ██║╚██████╔╝██║ ╚████║   ██║
  ╚═════╝  ╚═════╝  ╚═════╝     ╚═╝  ╚═╝ ╚═════╝ ╚═╝  ╚═══╝   ╚═╝
              Bug Bounty Automation Framework v1.0
EOF
}

usage() {
  echo -e "${BOLD}Usage:${RESET} $0 -d <domain> [options]"
  echo ""
  echo -e "${BOLD}Options:${RESET}"
  echo "  -d  <domain>      Target domain (required)"
  echo "  -o  <dir>         Output directory (default: ./results)"
  echo "  -t  <threads>     Thread count (default: 50)"
  echo "  -s  <severities>  Nuclei severities: low,medium,high,critical (default: medium,high,critical)"
  echo "  -w  <webhook_url> Discord webhook URL for notifications"
  echo "  --skip-recon      Skip subdomain enumeration (use existing subdomains)"
  echo "  --skip-scan       Skip Nuclei scanning (recon only)"
  echo "  -h                Show this help"
  echo ""
  echo -e "${BOLD}Examples:${RESET}"
  echo "  ./hunt.sh -d example.com"
  echo "  ./hunt.sh -d example.com -w https://discord.com/api/webhooks/xxx/yyy"
  echo "  ./hunt.sh -d example.com --skip-recon -s high,critical"
  exit 0
}

# ── Argument Parsing ─────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d) TARGET="$2"; shift 2 ;;
    -o) OUTPUT_BASE="$2"; shift 2 ;;
    -t) THREADS="$2"; shift 2 ;;
    -s) SEVERITY="$2"; shift 2 ;;
    -w) DISCORD_WEBHOOK="$2"; NOTIFY=true; shift 2 ;;
    --skip-recon) SKIP_RECON=true; shift ;;
    --skip-scan)  SKIP_SCAN=true;  shift ;;
    -h|--help) usage ;;
    *) echo -e "${RED}[!] Unknown option: $1${RESET}"; usage ;;
  esac
done

[[ -z "$TARGET" ]] && { echo -e "${RED}[!] Target domain is required. Use -d <domain>${RESET}"; usage; }

# ── Setup directories ────────────────────────────────────────
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
OUT="${OUTPUT_BASE}/${TARGET}/${TIMESTAMP}"
mkdir -p "${OUT}"/{recon,scan,reports}

LOGFILE="${OUT}/hunt.log"
exec > >(tee -a "$LOGFILE") 2>&1

# ── Helpers ──────────────────────────────────────────────────
log()  { echo -e "${CYAN}[*]${RESET} $*"; }
ok()   { echo -e "${GREEN}[+]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
err()  { echo -e "${RED}[-]${RESET} $*"; }

check_tool() {
  command -v "$1" &>/dev/null || { err "Missing tool: $1. Run ./setup.sh first."; exit 1; }
}

notify_discord() {
  local msg="$1"
  [[ "$NOTIFY" == true && -n "$DISCORD_WEBHOOK" ]] || return 0
  curl -s -X POST "$DISCORD_WEBHOOK" \
    -H "Content-Type: application/json" \
    -d "{\"content\": \"${msg}\"}" >/dev/null 2>&1 || true
}

count_lines() { [[ -f "$1" ]] && wc -l < "$1" || echo 0; }

# ── Tool checks ──────────────────────────────────────────────
check_tool subfinder
check_tool httpx
check_tool nuclei
check_tool amass

# ── Start ────────────────────────────────────────────────────
clear
banner
echo ""
echo -e "${BOLD}  Target   :${RESET} ${TARGET}"
echo -e "${BOLD}  Output   :${RESET} ${OUT}"
echo -e "${BOLD}  Severity :${RESET} ${SEVERITY}"
echo -e "${BOLD}  Threads  :${RESET} ${THREADS}"
echo -e "${BOLD}  Notify   :${RESET} ${NOTIFY}"
echo -e "${BOLD}  Started  :${RESET} $(date)"
echo ""

notify_discord "🚀 **Bug Hunt Started** | Target: \`${TARGET}\` | $(date)"

# ════════════════════════════════════════════════════════════
# PHASE 1 — SUBDOMAIN ENUMERATION
# ════════════════════════════════════════════════════════════
if [[ "$SKIP_RECON" == false ]]; then
  echo -e "\n${BOLD}━━━ PHASE 1: SUBDOMAIN ENUMERATION ━━━${RESET}\n"

  log "Running Subfinder on ${TARGET}..."
  subfinder -d "${TARGET}" \
    -o "${OUT}/recon/subfinder.txt" \
    -silent \
    -t "${THREADS}" 2>/dev/null || warn "Subfinder encountered errors (partial results may exist)"
  ok "Subfinder found $(count_lines "${OUT}/recon/subfinder.txt") subdomains"

  log "Running Amass (passive) on ${TARGET}..."
  amass enum -passive \
    -d "${TARGET}" \
    -o "${OUT}/recon/amass.txt" \
    -timeout 10 2>/dev/null || warn "Amass encountered errors (partial results may exist)"
  ok "Amass found $(count_lines "${OUT}/recon/amass.txt") subdomains"

  log "Merging and deduplicating results..."
  cat "${OUT}/recon/subfinder.txt" "${OUT}/recon/amass.txt" 2>/dev/null \
    | sort -u \
    > "${OUT}/recon/all_subdomains.txt"
  TOTAL_SUBS=$(count_lines "${OUT}/recon/all_subdomains.txt")
  ok "Total unique subdomains: ${TOTAL_SUBS}"

else
  warn "Skipping recon — looking for existing subdomain file..."
  EXISTING="${OUTPUT_BASE}/${TARGET}/all_subdomains.txt"
  if [[ -f "$EXISTING" ]]; then
    cp "$EXISTING" "${OUT}/recon/all_subdomains.txt"
    ok "Loaded $(count_lines "${OUT}/recon/all_subdomains.txt") subdomains from ${EXISTING}"
  else
    err "No existing subdomain file found at ${EXISTING}. Run without --skip-recon first."
    exit 1
  fi
fi

# ════════════════════════════════════════════════════════════
# PHASE 2 — LIVE HOST VALIDATION
# ════════════════════════════════════════════════════════════
echo -e "\n${BOLD}━━━ PHASE 2: LIVE HOST VALIDATION ━━━${RESET}\n"

log "Probing live hosts with HTTPX..."
httpx \
  -l "${OUT}/recon/all_subdomains.txt" \
  -o "${OUT}/recon/live_hosts.txt" \
  -title \
  -status-code \
  -tech-detect \
  -content-length \
  -follow-redirects \
  -threads "${THREADS}" \
  -silent 2>/dev/null || warn "HTTPX encountered some errors"

LIVE_COUNT=$(count_lines "${OUT}/recon/live_hosts.txt")
ok "Live hosts found: ${LIVE_COUNT}"

# Extract just the URLs for Nuclei
grep -oP 'https?://[^\s]+' "${OUT}/recon/live_hosts.txt" \
  > "${OUT}/recon/live_urls.txt" 2>/dev/null || true

# Also save plain hostnames
awk '{print $1}' "${OUT}/recon/live_hosts.txt" \
  > "${OUT}/recon/live_plain.txt" 2>/dev/null || true

notify_discord "🔍 **Recon Complete** | Target: \`${TARGET}\` | Subdomains: ${TOTAL_SUBS:-0} | Live: ${LIVE_COUNT}"

# ════════════════════════════════════════════════════════════
# PHASE 3 — VULNERABILITY SCANNING
# ════════════════════════════════════════════════════════════
if [[ "$SKIP_SCAN" == false ]]; then
  echo -e "\n${BOLD}━━━ PHASE 3: VULNERABILITY SCANNING ━━━${RESET}\n"

  log "Updating Nuclei templates..."
  nuclei -update-templates -silent 2>/dev/null || warn "Could not update Nuclei templates (using existing)"

  if [[ ! -s "${OUT}/recon/live_plain.txt" ]]; then
    warn "No live hosts to scan. Exiting scan phase."
  else
    log "Running Nuclei scan (severities: ${SEVERITY})..."
    nuclei \
      -l "${OUT}/recon/live_plain.txt" \
      -severity "${SEVERITY}" \
      -o "${OUT}/scan/nuclei_results.txt" \
      -json-export "${OUT}/scan/nuclei_results.json" \
      -stats \
      -c "${THREADS}" \
      -silent 2>/dev/null || warn "Nuclei scan encountered errors"

    VULN_COUNT=$(count_lines "${OUT}/scan/nuclei_results.txt")
    ok "Vulnerabilities found: ${VULN_COUNT}"

    # ── Generate summary report ──────────────────────────────
    log "Generating summary report..."
    bash "$(dirname "$0")/report.sh" "${OUT}" "${TARGET}" "${SEVERITY}"

    # ── Notify ──────────────────────────────────────────────
    if [[ "$VULN_COUNT" -gt 0 ]]; then
      notify_discord "⚠️ **Scan Complete** | Target: \`${TARGET}\` | **${VULN_COUNT} potential vulnerabilities found!** | Check results: \`${OUT}\`"
    else
      notify_discord "✅ **Scan Complete** | Target: \`${TARGET}\` | No vulnerabilities found at severity: ${SEVERITY}"
    fi
  fi
else
  warn "Skipping vulnerability scan (--skip-scan flag set)"
fi

# ════════════════════════════════════════════════════════════
# DONE
# ════════════════════════════════════════════════════════════
echo ""
echo -e "${GREEN}${BOLD}━━━ HUNT COMPLETE ━━━${RESET}"
echo -e "  📁 Results : ${OUT}"
echo -e "  📄 Log     : ${LOGFILE}"
echo -e "  🕒 Finished: $(date)"
echo ""
