#!/usr/bin/env bash
# ============================================================
#  setup.sh — Install all bug bounty tools
#  Run once: sudo ./setup.sh
# ============================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

log()  { echo -e "${CYAN}[*]${RESET} $*"; }
ok()   { echo -e "${GREEN}[+]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
err()  { echo -e "${RED}[-]${RESET} $*"; exit 1; }

# ── Root check ───────────────────────────────────────────────
[[ "$(id -u)" -eq 0 ]] || err "Please run as root: sudo ./setup.sh"

echo -e "\n${BOLD}  Bug Bounty Toolkit — Setup Script${RESET}\n"

# ── System deps ──────────────────────────────────────────────
log "Updating package lists..."
apt-get update -qq

log "Installing system dependencies..."
apt-get install -y -qq \
  curl wget git unzip python3 python3-pip \
  snapd build-essential jq bc 2>/dev/null

# ── Go ───────────────────────────────────────────────────────
install_go() {
  if command -v go &>/dev/null; then
    ok "Go already installed: $(go version)"
    return
  fi
  log "Installing Go..."
  GO_VERSION="1.22.4"
  GO_TAR="go${GO_VERSION}.linux-amd64.tar.gz"
  wget -q "https://go.dev/dl/${GO_TAR}" -O /tmp/${GO_TAR}
  tar -C /usr/local -xzf /tmp/${GO_TAR}
  echo 'export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin' >> /etc/profile.d/go.sh
  export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin
  ok "Go installed: $(go version)"
}

install_go
export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin

# ── Go-based tools ───────────────────────────────────────────
install_go_tool() {
  local name="$1"
  local pkg="$2"
  if command -v "$name" &>/dev/null; then
    ok "${name} already installed"
    return
  fi
  log "Installing ${name}..."
  go install -v "${pkg}" 2>/dev/null
  BIN_PATH="${HOME}/go/bin/${name}"
  if [[ -f "$BIN_PATH" ]]; then
    cp "$BIN_PATH" /usr/local/bin/
    ok "${name} installed"
  else
    warn "${name} binary not found at expected path — check manually"
  fi
}

install_go_tool "subfinder" "github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest"
install_go_tool "httpx"     "github.com/projectdiscovery/httpx/cmd/httpx@latest"
install_go_tool "nuclei"    "github.com/projectdiscovery/nuclei/v2/cmd/nuclei@latest"
install_go_tool "notify"    "github.com/projectdiscovery/notify/cmd/notify@latest"
install_go_tool "dnsx"      "github.com/projectdiscovery/dnsx/cmd/dnsx@latest"
install_go_tool "katana"    "github.com/projectdiscovery/katana/cmd/katana@latest"
install_go_tool "gau"       "github.com/lc/gau/v2/cmd/gau@latest"

# ── Amass ────────────────────────────────────────────────────
if command -v amass &>/dev/null; then
  ok "Amass already installed"
else
  log "Installing Amass via snap..."
  systemctl start snapd 2>/dev/null || true
  snap install amass 2>/dev/null || {
    warn "Snap install failed — trying Go install for Amass..."
    install_go_tool "amass" "github.com/owasp-amass/amass/v4/...@latest"
  }
  ok "Amass installed"
fi

# ── Python packages ──────────────────────────────────────────
log "Installing Python packages..."
pip3 install -q requests rich tabulate 2>/dev/null
ok "Python packages installed"

# ── Nuclei templates ─────────────────────────────────────────
log "Downloading Nuclei templates..."
nuclei -update-templates -silent 2>/dev/null || warn "Nuclei template update failed — run manually: nuclei -update-templates"
ok "Nuclei templates ready"

# ── Directory structure ──────────────────────────────────────
log "Creating workspace directories..."
mkdir -p ~/bugbounty/{results,targets,templates/custom}
ok "Directories created at ~/bugbounty/"

# ── Permissions ──────────────────────────────────────────────
SCRIPT_DIR="$(dirname "$(realpath "$0")")"
chmod +x "${SCRIPT_DIR}"/*.sh 2>/dev/null || true

# ── Summary ──────────────────────────────────────────────────
echo ""
echo -e "${GREEN}${BOLD}━━━ SETUP COMPLETE ━━━${RESET}"
echo ""
echo "Tools installed:"
for tool in subfinder httpx nuclei amass notify dnsx katana gau; do
  if command -v "$tool" &>/dev/null; then
    echo -e "  ${GREEN}✓${RESET} ${tool}"
  else
    echo -e "  ${RED}✗${RESET} ${tool} (not found — may need manual install)"
  fi
done
echo ""
echo -e "Run your first hunt:"
echo -e "  ${BOLD}./hunt.sh -d target.com${RESET}"
echo ""
echo -e "With Discord notifications:"
echo -e "  ${BOLD}./hunt.sh -d target.com -w https://discord.com/api/webhooks/xxx/yyy${RESET}"
echo ""
