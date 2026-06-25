#!/usr/bin/env bash
# ============================================================
#  report.sh — Generate a human-readable HTML + TXT summary
#  Called by hunt.sh, or standalone: ./report.sh <out_dir> <target> <severity>
# ============================================================

set -euo pipefail

OUT="${1:-}"
TARGET="${2:-unknown}"
SEVERITY="${3:-medium,high,critical}"

[[ -z "$OUT" ]] && { echo "Usage: $0 <output_dir> <target> [severity]"; exit 1; }

NUCLEI_JSON="${OUT}/scan/nuclei_results.json"
NUCLEI_TXT="${OUT}/scan/nuclei_results.txt"
LIVE_HOSTS="${OUT}/recon/live_hosts.txt"
REPORT_TXT="${OUT}/reports/summary.txt"
REPORT_HTML="${OUT}/reports/summary.html"

count_lines() { [[ -f "$1" ]] && wc -l < "$1" || echo 0; }

# ── Severity counts ──────────────────────────────────────────
count_severity() {
  local sev="$1"
  [[ -f "$NUCLEI_JSON" ]] || { echo 0; return; }
  grep -c "\"severity\":\"${sev}\"" "$NUCLEI_JSON" 2>/dev/null || echo 0
}

CRITICAL=$(count_severity "critical")
HIGH=$(count_severity "high")
MEDIUM=$(count_severity "medium")
LOW=$(count_severity "low")
INFO=$(count_severity "info")
TOTAL=$(count_lines "$NUCLEI_TXT")
LIVE=$(count_lines "$LIVE_HOSTS")

TIMESTAMP=$(date)

# ════════════════════════════════════════════════════════════
# TEXT REPORT
# ════════════════════════════════════════════════════════════
cat > "$REPORT_TXT" << EOF
══════════════════════════════════════════════════════════
  BUG BOUNTY HUNT REPORT
══════════════════════════════════════════════════════════
  Target     : ${TARGET}
  Severity   : ${SEVERITY}
  Generated  : ${TIMESTAMP}
  Output Dir : ${OUT}
══════════════════════════════════════════════════════════

RECONNAISSANCE SUMMARY
──────────────────────
  Subdomains (all)  : $(count_lines "${OUT}/recon/all_subdomains.txt" 2>/dev/null || echo 0)
  Live Hosts        : ${LIVE}

VULNERABILITY SUMMARY
──────────────────────
  Critical  : ${CRITICAL}
  High      : ${HIGH}
  Medium    : ${MEDIUM}
  Low       : ${LOW}
  Info      : ${INFO}
  Total     : ${TOTAL}

EOF

# Append raw findings
if [[ -f "$NUCLEI_TXT" && -s "$NUCLEI_TXT" ]]; then
  echo "RAW FINDINGS" >> "$REPORT_TXT"
  echo "──────────────────────" >> "$REPORT_TXT"
  cat "$NUCLEI_TXT" >> "$REPORT_TXT"
else
  echo "No vulnerabilities found at the specified severity levels." >> "$REPORT_TXT"
fi

# ════════════════════════════════════════════════════════════
# HTML REPORT
# ════════════════════════════════════════════════════════════

# Build findings table rows from JSON if available
ROWS=""
if [[ -f "$NUCLEI_JSON" && -s "$NUCLEI_JSON" ]]; then
  while IFS= read -r line; do
    host=$(echo "$line" | python3 -c "import sys,json; d=json.loads(sys.stdin.read()); print(d.get('host',''))" 2>/dev/null || echo "")
    template=$(echo "$line" | python3 -c "import sys,json; d=json.loads(sys.stdin.read()); print(d.get('template-id',''))" 2>/dev/null || echo "")
    sev=$(echo "$line" | python3 -c "import sys,json; d=json.loads(sys.stdin.read()); print(d.get('info',{}).get('severity',''))" 2>/dev/null || echo "")
    name=$(echo "$line" | python3 -c "import sys,json; d=json.loads(sys.stdin.read()); print(d.get('info',{}).get('name',''))" 2>/dev/null || echo "")
    matched=$(echo "$line" | python3 -c "import sys,json; d=json.loads(sys.stdin.read()); print(d.get('matched-at',''))" 2>/dev/null || echo "")

    sev_lower=$(echo "$sev" | tr '[:upper:]' '[:lower:]')
    case "$sev_lower" in
      critical) color="#dc2626" ;;
      high)     color="#ea580c" ;;
      medium)   color="#d97706" ;;
      low)      color="#65a30d" ;;
      *)        color="#6b7280" ;;
    esac

    ROWS+="<tr><td>${host}</td><td>${name}</td><td><span class='badge' style='background:${color}'>${sev}</span></td><td class='mono'>${matched}</td><td class='mono small'>${template}</td></tr>"
  done < "$NUCLEI_JSON"
fi

cat > "$REPORT_HTML" << HTMLEOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Bug Bounty Report — ${TARGET}</title>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: 'Segoe UI', system-ui, sans-serif; background: #0f172a; color: #e2e8f0; padding: 2rem; }
  h1 { font-size: 1.75rem; color: #38bdf8; margin-bottom: 0.25rem; }
  .meta { color: #64748b; font-size: 0.875rem; margin-bottom: 2rem; }
  .cards { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 1rem; margin-bottom: 2rem; }
  .card { background: #1e293b; border-radius: 10px; padding: 1.25rem; text-align: center; border-top: 3px solid #334155; }
  .card.critical { border-color: #dc2626; }
  .card.high     { border-color: #ea580c; }
  .card.medium   { border-color: #d97706; }
  .card.low      { border-color: #65a30d; }
  .card.live     { border-color: #38bdf8; }
  .card .num { font-size: 2rem; font-weight: 700; line-height: 1; }
  .card .label { font-size: 0.75rem; color: #94a3b8; margin-top: 0.25rem; text-transform: uppercase; letter-spacing: 0.05em; }
  .card.critical .num { color: #dc2626; }
  .card.high .num     { color: #ea580c; }
  .card.medium .num   { color: #d97706; }
  .card.low .num      { color: #65a30d; }
  .card.live .num     { color: #38bdf8; }
  h2 { font-size: 1.1rem; color: #94a3b8; margin: 1.5rem 0 0.75rem; text-transform: uppercase; letter-spacing: 0.05em; }
  table { width: 100%; border-collapse: collapse; background: #1e293b; border-radius: 10px; overflow: hidden; }
  th { background: #0f172a; padding: 0.75rem 1rem; text-align: left; font-size: 0.75rem; color: #64748b; text-transform: uppercase; letter-spacing: 0.05em; }
  td { padding: 0.75rem 1rem; border-top: 1px solid #0f172a; font-size: 0.875rem; word-break: break-all; }
  tr:hover td { background: #243145; }
  .badge { display: inline-block; padding: 0.15rem 0.5rem; border-radius: 4px; color: #fff; font-size: 0.75rem; font-weight: 600; text-transform: uppercase; }
  .mono  { font-family: 'Courier New', monospace; font-size: 0.8rem; }
  .small { font-size: 0.7rem; color: #64748b; }
  .empty { background: #1e293b; border-radius: 10px; padding: 2rem; text-align: center; color: #64748b; }
  footer { margin-top: 2rem; text-align: center; color: #334155; font-size: 0.75rem; }
</style>
</head>
<body>
<h1>🎯 Bug Bounty Report</h1>
<p class="meta">Target: <strong style="color:#e2e8f0">${TARGET}</strong> &nbsp;|&nbsp; Generated: ${TIMESTAMP} &nbsp;|&nbsp; Severities: ${SEVERITY}</p>

<div class="cards">
  <div class="card live"><div class="num">${LIVE}</div><div class="label">Live Hosts</div></div>
  <div class="card critical"><div class="num">${CRITICAL}</div><div class="label">Critical</div></div>
  <div class="card high"><div class="num">${HIGH}</div><div class="label">High</div></div>
  <div class="card medium"><div class="num">${MEDIUM}</div><div class="label">Medium</div></div>
  <div class="card low"><div class="num">${LOW}</div><div class="label">Low</div></div>
</div>

<h2>Vulnerability Findings</h2>
HTMLEOF

if [[ -n "$ROWS" ]]; then
  cat >> "$REPORT_HTML" << HTMLEOF
<table>
  <thead><tr><th>Host</th><th>Name</th><th>Severity</th><th>Matched At</th><th>Template</th></tr></thead>
  <tbody>${ROWS}</tbody>
</table>
HTMLEOF
else
  echo '<div class="empty">No vulnerabilities found at the specified severity levels.</div>' >> "$REPORT_HTML"
fi

cat >> "$REPORT_HTML" << HTMLEOF
<footer>Generated by Bug Hunt Automation Framework</footer>
</body>
</html>
HTMLEOF

echo -e "\033[0;32m[+]\033[0m Report saved:"
echo "    TXT  → ${REPORT_TXT}"
echo "    HTML → ${REPORT_HTML}"
