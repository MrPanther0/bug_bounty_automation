#!/usr/bin/env bash
# ============================================================
#  schedule.sh — Set up or remove cron jobs for automated hunts
#  Usage:
#    ./schedule.sh add    targets.txt [discord_webhook]
#    ./schedule.sh remove
#    ./schedule.sh status
# ============================================================

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; RESET='\033[0m'

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
CRON_TAG="# bugbounty-automation"

ACTION="${1:-status}"

case "$ACTION" in

  add)
    TARGETS_FILE="${2:-}"
    WEBHOOK="${3:-}"

    [[ -z "$TARGETS_FILE" ]] && {
      echo -e "${RED}Usage: $0 add <targets_file> [discord_webhook_url]${RESET}"
      exit 1
    }
    [[ -f "$TARGETS_FILE" ]] || { echo -e "${RED}Targets file not found: ${TARGETS_FILE}${RESET}"; exit 1; }

    # Build cron command
    BATCH_CMD="${SCRIPT_DIR}/batch.sh $(realpath "$TARGETS_FILE")"
    [[ -n "$WEBHOOK" ]] && BATCH_CMD+=" -w ${WEBHOOK}"
    BATCH_CMD+=" >> ${SCRIPT_DIR}/cron.log 2>&1"

    # Add to crontab (runs daily at 2 AM)
    CRON_LINE="0 2 * * * ${BATCH_CMD} ${CRON_TAG}"

    # Remove old entry if exists
    (crontab -l 2>/dev/null | grep -v "$CRON_TAG" || true) | crontab -

    # Add new entry
    (crontab -l 2>/dev/null; echo "$CRON_LINE") | crontab -

    echo -e "${GREEN}[+] Cron job added — runs daily at 2:00 AM${RESET}"
    echo -e "    Command: ${BATCH_CMD}"
    echo -e "    Log:     ${SCRIPT_DIR}/cron.log"
    echo ""
    echo -e "    View scheduled jobs: ${BOLD}crontab -l${RESET}"
    ;;

  remove)
    (crontab -l 2>/dev/null | grep -v "$CRON_TAG" || true) | crontab -
    echo -e "${YELLOW}[!] Bug bounty cron job removed${RESET}"
    ;;

  status)
    echo -e "\n${BOLD}Current cron jobs:${RESET}"
    if crontab -l 2>/dev/null | grep -q "$CRON_TAG"; then
      crontab -l | grep "$CRON_TAG"
      echo -e "\n${GREEN}[+] Automation is ACTIVE${RESET}"
    else
      echo -e "${YELLOW}  No bug bounty cron jobs scheduled.${RESET}"
      echo -e "  Run: ${BOLD}./schedule.sh add targets.txt${RESET}"
    fi
    ;;

  *)
    echo -e "${RED}Unknown action: ${ACTION}${RESET}"
    echo "  Usage: $0 [add|remove|status]"
    exit 1
    ;;
esac
