#!/usr/bin/env bash
# ============================================================
#  batch.sh — Run hunt.sh against multiple targets from a file
#  Usage: ./batch.sh targets.txt [OPTIONS passed to hunt.sh]
#
#  targets.txt format (one domain per line, # = comment):
#    example.com
#    # skip this one for now
#    another.com
# ============================================================

set -euo pipefail

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; RESET='\033[0m'

TARGETS_FILE="${1:-}"
[[ -z "$TARGETS_FILE" || ! -f "$TARGETS_FILE" ]] && {
  echo -e "${RED}Usage: $0 <targets_file> [hunt.sh options]${RESET}"
  echo "  Example: ./batch.sh targets.txt -w https://discord.com/api/webhooks/xxx/yyy"
  echo ""
  echo "  targets.txt format:"
  echo "    example.com"
  echo "    another-target.com"
  echo "    # commented lines are skipped"
  exit 1
}

# Remove targets file from args so the rest passes to hunt.sh
shift
HUNT_ARGS=("$@")

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
HUNT="${SCRIPT_DIR}/hunt.sh"

[[ -x "$HUNT" ]] || { echo -e "${RED}hunt.sh not found or not executable at ${HUNT}${RESET}"; exit 1; }

# Read targets (skip blank lines and comments)
mapfile -t TARGETS < <(grep -v '^\s*#' "$TARGETS_FILE" | grep -v '^\s*$' | awk '{print $1}')

TOTAL="${#TARGETS[@]}"
[[ "$TOTAL" -eq 0 ]] && { echo -e "${YELLOW}No targets found in ${TARGETS_FILE}${RESET}"; exit 0; }

echo -e "\n${BOLD}  Batch Bug Hunt — ${TOTAL} target(s) loaded${RESET}\n"

PASS=0; FAIL=0; IDX=0

for target in "${TARGETS[@]}"; do
  IDX=$((IDX + 1))
  echo -e "${CYAN}[${IDX}/${TOTAL}]${RESET} Starting hunt on ${BOLD}${target}${RESET}..."
  echo "────────────────────────────────────────────"

  if bash "$HUNT" -d "$target" "${HUNT_ARGS[@]}"; then
    PASS=$((PASS + 1))
    echo -e "${GREEN}[+] ${target} — DONE${RESET}"
  else
    FAIL=$((FAIL + 1))
    echo -e "${RED}[-] ${target} — FAILED (continuing to next)${RESET}"
  fi

  echo ""
  # Small delay between targets to avoid rate-limiting
  sleep 5
done

echo -e "\n${BOLD}━━━ BATCH COMPLETE ━━━${RESET}"
echo -e "  Completed : ${GREEN}${PASS}${RESET}"
echo -e "  Failed    : ${RED}${FAIL}${RESET}"
echo -e "  Total     : ${TOTAL}"
