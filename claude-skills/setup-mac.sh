#!/usr/bin/env bash
# setup-mac.sh — install the CLIs behind file-to-markdown / codebase-graph /
# security-audit --active / docs-lookup on macOS, plus Python 3.12.
#
# Usage:  ./setup-mac.sh
# Safe to re-run: already-installed tools are skipped.
#
# What it does
#   1. brew install python@3.12 pipx
#   2. puts Python 3.12 first on PATH (~/.zprofile), so `python` / `python3` = 3.12.
#      Apple's /usr/bin/python3 (3.9) is left untouched.
#   3. pipx (isolated venvs on 3.12): markitdown[all], graphifyy, strix-agent
#   4. graphify install  -> registers the /graphify skill for Claude Code
#   5. npm i -g ctx7     -> Context7 CLI (login is a separate, interactive step)
#   6. checks Docker (needed by Strix) and prints a summary
# Interactive logins (ctx7 login) are NOT run here; see the summary at the end.
set -uo pipefail

ok()   { printf '  \033[32mOK\033[0m   %s\n' "$*"; }
warn() { printf '  \033[33mWARN\033[0m %s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }

command -v brew >/dev/null || { echo "Homebrew not found: https://brew.sh"; exit 1; }

step "1. Python 3.12 and pipx"
brew list python@3.12 >/dev/null 2>&1 || brew install python@3.12
brew list pipx >/dev/null 2>&1 || brew install pipx
PY312="$(brew --prefix python@3.12)/bin/python3.12"
"$PY312" --version && ok "python3.12 at $PY312"

step "2. Python 3.12 first on PATH"
PYBIN="$(brew --prefix python@3.12)/libexec/bin"   # stable opt/ symlink, has python/python3/pip
PATH_LINE="export PATH=\"$PYBIN:\$HOME/.local/bin:\$PATH\""
touch "$HOME/.zprofile"
if grep -qF "$PYBIN" "$HOME/.zprofile"; then
  ok "already in ~/.zprofile"
else
  printf '\n# Python 3.12 + pipx tools (added by claude-skills/setup-mac.sh)\n%s\n' "$PATH_LINE" >> "$HOME/.zprofile"
  ok "added to ~/.zprofile"
fi
export PATH="$PYBIN:$HOME/.local/bin:$PATH"
pipx ensurepath >/dev/null 2>&1 || true

step "3. pipx tools on Python 3.12"
pipx_get() {  # $1 = package spec, $2 = command it provides
  if command -v "$2" >/dev/null; then ok "$2 already installed"; return; fi
  pipx install --python "$PY312" "$1" && ok "installed $1" || warn "failed: $1"
}
pipx_get 'markitdown[all]' markitdown
pipx_get graphifyy graphify
pipx_get strix-agent strix

step "4. Register graphify skill for Claude Code"
if command -v graphify >/dev/null; then
  graphify install && ok "graphify skill registered" || warn "graphify install failed"
fi

step "4b. uv (runs the natural-japanese lint scripts)"
command -v uv >/dev/null && ok "uv already installed" || { brew install uv && ok "installed uv"; }

step "5. Context7 CLI"
command -v npm >/dev/null || { warn "npm not found (install Node.js)"; }
command -v ctx7 >/dev/null && ok "ctx7 already installed" || { npm i -g ctx7@latest && ok "installed ctx7"; }

step "6. Docker (needed by Strix scans)"
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  ok "Docker is running"
else
  warn "Docker not running. Install/launch Docker Desktop (brew install --cask docker) or OrbStack before Strix scans."
fi

step "Summary"
printf '  %-12s %s\n' python3 "$(python3 --version 2>&1)"
for c in markitdown graphify strix ctx7 uv; do
  if command -v "$c" >/dev/null; then printf '  %-12s OK\n' "$c"; else printf '  %-12s MISSING\n' "$c"; fi
done
cat <<'EOF'

Next (interactive, run one at a time):
  exec zsh -l                 # reload PATH in this terminal
  ctx7 login                  # Context7 CLI sign-in
In Claude Code (type these inside a `claude` session):
  /plugin marketplace add nextlevelbuilder/ui-ux-pro-max-skill
  /plugin install ui-ux-pro-max@ui-ux-pro-max-skill
EOF
