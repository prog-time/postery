#!/bin/bash
set -e

cd "$(dirname "$0")"

GREEN="\033[0;32m"
CYAN="\033[0;36m"
YELLOW="\033[1;33m"
RESET="\033[0m"

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════╗${RESET}"
echo -e "${CYAN}║    Postery  —  Create / Update Admin     ║${RESET}"
echo -e "${CYAN}╚══════════════════════════════════════════╝${RESET}"
echo ""

# ── Virtual environment ──────────────────────────────────────────────────────
if [ ! -f ".venv/bin/activate" ]; then
    echo -e "${YELLOW}[1/3] Creating virtual environment...${RESET}"
    rm -rf .venv
    if ! python3 -m venv .venv 2>/dev/null; then
        echo -e "${YELLOW}      python3-venv не найден. Устанавливаю...${RESET}"
        sudo apt install -y python3-venv python3-pip
        python3 -m venv .venv
    fi
else
    echo -e "${GREEN}[1/3] Virtual environment found.${RESET}"
fi

source .venv/bin/activate

# ── Dependencies ─────────────────────────────────────────────────────────────
echo -e "${YELLOW}[2/3] Installing dependencies...${RESET}"
pip install -q -r requirements.txt
echo -e "${GREEN}      Done.${RESET}"

# ── Run script ───────────────────────────────────────────────────────────────
echo -e "${CYAN}[3/3] Running create_superadmin.py...${RESET}"
echo ""
python3 create_superadmin.py
