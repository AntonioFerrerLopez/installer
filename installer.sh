#!/usr/bin/env bash
# =============================================================================
#  setup.sh — Post-install setup for Pop!_OS / Ubuntu
#  Uso: chmod +x setup.sh && ./setup.sh
# =============================================================================

set -euo pipefail

# ──────────────────────────────────────────────────────────────────────────────
#  COLORES
# ──────────────────────────────────────────────────────────────────────────────
R='\033[0;31m'  G='\033[0;32m'  Y='\033[1;33m'  C='\033[0;36m'
M='\033[0;35m'  W='\033[1;37m'  DIM='\033[2m'
BOLD='\033[1m'  RESET='\033[0m'
BG_BLUE='\033[44m'  BG_CYAN='\033[46m'

info()    { echo -e "${C}${BOLD}[INFO]${RESET}  $*"; }
success() { echo -e "${G}${BOLD}[ OK ]${RESET}  $*"; }
warn()    { echo -e "${Y}${BOLD}[WARN]${RESET}  $*"; }
error()   { echo -e "${R}${BOLD}[ERR ]${RESET}  $*" >&2; }
section() {
  echo -e "\n${BG_BLUE}${W}${BOLD}  ▸ $*  ${RESET}"
  echo -e "${DIM}────────────────────────────────────────${RESET}\n"
}

# ──────────────────────────────────────────────────────────────────────────────
#  VALIDACIONES PREVIAS
# ──────────────────────────────────────────────────────────────────────────────
if [[ $EUID -eq 0 ]]; then
  error "No ejecutes como root. El script pide sudo internamente."
  exit 1
fi

REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
export HOME="$REAL_HOME"
ZSHRC="$REAL_HOME/.zshrc"
LOGFILE="$REAL_HOME/setup_errors.log"
: > "$LOGFILE"

pkg_installed() { dpkg -s "$1" &>/dev/null; }
cmd_exists()    { command -v "$1" &>/dev/null; }
apt_install()   { sudo apt-get install -y --no-install-recommends "$@" 2>>"$LOGFILE"; }

# ──────────────────────────────────────────────────────────────────────────────
#  DEFINICIÓN DE PAQUETES
#  Formato: "ID|Nombre visible|Categoría|Descripción corta|seleccionado(1/0)"
# ──────────────────────────────────────────────────────────────────────────────
declare -a PACKAGES=(
  # ── Terminal & Shell ──────────────────────────────────────────────────────
  "ghostty|Ghostty|Terminal & Shell|Terminal GPU-acelerada de última generación|1"
  "zsh|Zsh + Oh My Zsh|Terminal & Shell|Shell moderno con plugins y temas|1"
  "p10k|Powerlevel10k|Terminal & Shell|Tema bonito con íconos y git info|1"
  "tmux|tmux|Terminal & Shell|Multiplexor: paneles y sesiones persistentes|1"
  "fzf|fzf|Terminal & Shell|Búsqueda fuzzy universal (Ctrl+R historial)|1"
  "zoxide|zoxide|Terminal & Shell|cd inteligente que aprende tus rutas|1"
  # ── Editores ─────────────────────────────────────────────────────────────
  "nvim|Neovim|Editores|Editor de código modal, extensible con Lua|1"
  "lazyvim|LazyVim|Editores|Distribución de Neovim lista con LSP y todo|1"
  "vscode|VS Code|Editores|Editor visual con extensiones y GUI|1"
  "antigravity|Google Antigravity|Editores|IDE agente-first de Google con Gemini 3|1"
  # ── CLI Tools ─────────────────────────────────────────────────────────────
  "lsd|lsd|CLI Tools|ls con íconos, colores y columnas|1"
  "bat|bat / batcat|CLI Tools|cat con sintaxis coloreada y numeración|1"
  "ripgrep|ripgrep (rg)|CLI Tools|Búsqueda de texto ultrarrápida en proyectos|1"
  "fd|fd|CLI Tools|find moderno: más rápido y sintaxis humana|1"
  "delta|delta|CLI Tools|Diff con sintaxis coloreada para git|1"
  "dust|dust|CLI Tools|du visual: uso de disco en árbol|1"
  "procs|procs|CLI Tools|ps moderno con colores y filtros|1"
  "btop|btop|CLI Tools|Monitor de sistema con gráficas en terminal|1"
  "ranger|ranger|CLI Tools|Explorador de archivos visual en terminal|1"
  # ── Git & VCS ─────────────────────────────────────────────────────────────
  "git|git|Git & VCS|Sistema de control de versiones|1"
  "gh|GitHub CLI|Git & VCS|CLI oficial de GitHub para PRs, issues, etc.|1"
  "lazygit|lazygit|Git & VCS|TUI visual para git: diff, stage, push en 1 tecla|1"
  # ── IA & Agentes ──────────────────────────────────────────────────────────
  "opencode|OpenCode|IA & Agentes|Agente IA open-source para la terminal (TUI)|1"
  "ollama|Ollama|IA & Agentes|Corre LLMs localmente (LLaMA, Mistral, Qwen...)|1"
  # ── Lenguajes & Runtimes ──────────────────────────────────────────────────
  "rust|Rust|Lenguajes & Runtimes|Lenguaje de sistemas ultrarrápido con cargo|1"
  "nvm|Node.js (nvm)|Lenguajes & Runtimes|Node.js LTS con gestión de versiones|1"
  "bun|Bun|Lenguajes & Runtimes|Runtime JS ultrarrápido: bundler + pkg manager|1"
  "python|Python + IA stack|Lenguajes & Runtimes|Python3 + numpy, torch, transformers, jupyter|1"
  "uv|uv|Lenguajes & Runtimes|Gestor de paquetes Python ultrarrápido (Rust)|1"
  # ── DevOps ────────────────────────────────────────────────────────────────
  "docker|Docker + Compose|DevOps|Contenedores con docker compose incluido|1"
  "lazydocker|lazydocker|DevOps|TUI visual para Docker: contenedores y logs|1"
  "k9s|k9s|DevOps|TUI para Kubernetes: gestión visual de clusters|0"
  # ── Dotfiles ──────────────────────────────────────────────────────────────
  "dotly|dotly (codelitv)|Dotfiles|Framework de dotfiles de CodelyTV|1"
  # ── Navegadores ───────────────────────────────────────────────────────────
  "chrome|Google Chrome|Navegadores|Necesario para Antigravity y uso general|1"
)

# ──────────────────────────────────────────────────────────────────────────────
#  PARSEAR PAQUETES
# ──────────────────────────────────────────────────────────────────────────────
declare -a PKG_IDS=()
declare -a PKG_NAMES=()
declare -a PKG_CATS=()
declare -a PKG_DESCS=()
declare -a PKG_SEL=()

for entry in "${PACKAGES[@]}"; do
  IFS='|' read -r id name cat desc sel <<< "$entry"
  PKG_IDS+=("$id")
  PKG_NAMES+=("$name")
  PKG_CATS+=("$cat")
  PKG_DESCS+=("$desc")
  PKG_SEL+=("$sel")
done

TOTAL=${#PKG_IDS[@]}
CURSOR=0

# ──────────────────────────────────────────────────────────────────────────────
#  DIBUJAR MENÚ
# ──────────────────────────────────────────────────────────────────────────────
draw_menu() {
  clear
  echo -e "${BG_CYAN}${R}${BOLD}"
  printf '%s\n' \
    "  ╔══════════════════════════════════════════════════════════════════╗  " \
    "  ║        🚀  DEV ENVIRONMENT SETUP — Pop!_OS / Ubuntu             ║  " \
    "  ║             Selecciona lo que quieres instalar                   ║  " \
    "  ╚══════════════════════════════════════════════════════════════════╝  "
  echo -e "${RESET}"
  echo -e "  ${DIM}↑ ↓ Mover  │  Espacio Marcar/desmarcar  │  A Todo  │  N Nada  │  Enter Instalar  │  Q Salir${RESET}"
  echo -e "  ${DIM}──────────────────────────────────────────────────────────────────────────────────${RESET}"

  local current_cat=""
  local selected_count=0

  for i in "${!PKG_IDS[@]}"; do
    [[ "${PKG_SEL[$i]}" == "1" ]] && (( selected_count++ )) || true

    if [[ "${PKG_CATS[$i]}" != "$current_cat" ]]; then
      current_cat="${PKG_CATS[$i]}"
      echo -e "\n  ${M}${BOLD}  ${current_cat}${RESET}"
    fi

    local check_str check_col prefix name_col desc_col
    if [[ "${PKG_SEL[$i]}" == "1" ]]; then
      check_str="✓"; check_col="${G}${BOLD}"
    else
      check_str=" "; check_col="${DIM}"
    fi

    if [[ "$i" -eq "$CURSOR" ]]; then
      prefix="  ${C}${BOLD}▶${RESET} "
      name_col="${BG_BLUE}${W}${BOLD}"
      desc_col="${C}"
    else
      prefix="    "
      name_col="${W}"
      desc_col="${DIM}"
    fi

    printf "  %s${check_col}[%s]${RESET} ${name_col}%-24s${RESET}  ${desc_col}%s${RESET}\n" \
      "$prefix" "$check_str" "${PKG_NAMES[$i]}" "${PKG_DESCS[$i]}"
  done

  echo -e "\n  ${DIM}──────────────────────────────────────────────────────────────────────────────────${RESET}"
  echo -e "  ${G}${BOLD}Seleccionados: ${selected_count}/${TOTAL}${RESET}   ${DIM}↵ Enter para instalar${RESET}\n"
}

# ──────────────────────────────────────────────────────────────────────────────
#  LOOP DEL MENÚ
# ──────────────────────────────────────────────────────────────────────────────
run_menu() {
  local old_stty
  old_stty=$(stty -g)
  stty -echo -icanon min 1 time 0
  tput civis 2>/dev/null || true

  trap 'stty "$old_stty"; tput cnorm 2>/dev/null || true; echo ""' EXIT INT TERM

  while true; do
    draw_menu

    local key seq
    IFS= read -rsn1 key

    case "$key" in
      $'\x1b')
        IFS= read -rsn2 -t 0.1 seq || seq=""
        case "$seq" in
          '[A') (( CURSOR > 0 ))          && (( CURSOR-- )) || true ;;
          '[B') (( CURSOR < TOTAL - 1 ))  && (( CURSOR++ )) || true ;;
        esac
        ;;
      ' ')
        if [[ "${PKG_SEL[$CURSOR]}" == "1" ]]; then
          PKG_SEL[$CURSOR]="0"
        else
          PKG_SEL[$CURSOR]="1"
        fi
        ;;
      'a'|'A') for i in "${!PKG_SEL[@]}"; do PKG_SEL[$i]="1"; done ;;
      'n'|'N') for i in "${!PKG_SEL[@]}"; do PKG_SEL[$i]="0"; done ;;
      '')  # Enter
        stty "$old_stty"
        tput cnorm 2>/dev/null || true
        trap - EXIT INT TERM
        break
        ;;
      'q'|'Q')
        stty "$old_stty"
        tput cnorm 2>/dev/null || true
        trap - EXIT INT TERM
        clear
        echo -e "\n${Y}Instalación cancelada.${RESET}"
        exit 0
        ;;
    esac
  done
  clear
}

# ──────────────────────────────────────────────────────────────────────────────
#  LANZAR MENÚ
# ──────────────────────────────────────────────────────────────────────────────
run_menu

# Mapa de selección
declare -A INSTALL=()
for i in "${!PKG_IDS[@]}"; do
  INSTALL["${PKG_IDS[$i]}"]="${PKG_SEL[$i]}"
done

is_selected() { [[ "${INSTALL[${1}]+x}" == "x" && "${INSTALL[${1}]}" == "1" ]]; }

# ──────────────────────────────────────────────────────────────────────────────
#  CONFIRMACIÓN
# ──────────────────────────────────────────────────────────────────────────────
echo -e "${BG_CYAN}${R}${BOLD}"
printf '%s\n' \
  "  ╔══════════════════════════════════════════════════════════════════╗  " \
  "  ║                    🛠   RESUMEN DE INSTALACIÓN                   ║  " \
  "  ╚══════════════════════════════════════════════════════════════════╝  "
echo -e "${RESET}"

echo -e "${G}${BOLD}Se instalarán:${RESET}"
for i in "${!PKG_IDS[@]}"; do
  [[ "${PKG_SEL[$i]}" == "1" ]] && echo -e "  ${G}✓${RESET}  ${PKG_NAMES[$i]}"
done
echo ""

read -rp "¿Confirmar instalación? [S/n] " CONFIRM
CONFIRM="${CONFIRM:-S}"
if [[ ! "$CONFIRM" =~ ^[Ss]$ ]]; then
  echo "Cancelado."; exit 0
fi
echo ""

# ══════════════════════════════════════════════════════════════════════════════
#  INSTALACIONES
# ══════════════════════════════════════════════════════════════════════════════

# ── BASE (siempre) ────────────────────────────────────────────────────────────
section "Base del sistema"
sudo apt-get update -qq
sudo apt-get upgrade -y
sudo apt-get install -y \
  curl wget git unzip zip build-essential ca-certificates \
  gnupg lsb-release software-properties-common apt-transport-https \
  xdg-utils fontconfig zsh jq python3 python3-pip
success "Sistema actualizado"

# ── GIT ───────────────────────────────────────────────────────────────────────
if is_selected "git"; then
  section "Git"
  cmd_exists git || apt_install git
  if [[ -z "$(git config --global user.name 2>/dev/null)" ]]; then
    read -rp "  Nombre para git: " GIT_NAME
    read -rp "  Email para git: "  GIT_EMAIL
    sudo -u "$REAL_USER" git config --global user.name  "$GIT_NAME"
    sudo -u "$REAL_USER" git config --global user.email "$GIT_EMAIL"
  fi
  sudo -u "$REAL_USER" git config --global init.defaultBranch main
  sudo -u "$REAL_USER" git config --global core.editor nvim
  sudo -u "$REAL_USER" git config --global pull.rebase false
  success "Git: $(git --version)"
fi

# ── ZSH + OH MY ZSH ───────────────────────────────────────────────────────────
if is_selected "zsh"; then
  section "Zsh + Oh My Zsh"
  [[ "$(getent passwd "$REAL_USER" | cut -d: -f7)" != "$(which zsh)" ]] && \
    sudo chsh -s "$(which zsh)" "$REAL_USER"
  OMZ_DIR="$REAL_HOME/.oh-my-zsh"
  if [[ ! -d "$OMZ_DIR" ]]; then
    sudo -u "$REAL_USER" sh -c \
      'RUNZSH=no CHSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"'
  fi
  ZSH_CUSTOM="$REAL_HOME/.oh-my-zsh/custom"
  [[ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] && \
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/zsh-users/zsh-autosuggestions \
      "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
  [[ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] && \
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/zsh-users/zsh-syntax-highlighting \
      "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
  sudo -u "$REAL_USER" sed -i \
    's/^plugins=(.*/plugins=(git docker docker-compose zsh-autosuggestions zsh-syntax-highlighting)/' \
    "$ZSHRC" 2>/dev/null || true
  success "Oh My Zsh instalado"
fi

# ── POWERLEVEL10K ─────────────────────────────────────────────────────────────
if is_selected "p10k"; then
  section "Powerlevel10k + Fuentes MesloLGS NF"
  FONTS_DIR="$REAL_HOME/.local/share/fonts"
  mkdir -p "$FONTS_DIR"
  FONT_BASE="https://github.com/romkatv/powerlevel10k-media/raw/master"
  for font in "MesloLGS NF Regular.ttf" "MesloLGS NF Bold.ttf" \
               "MesloLGS NF Italic.ttf" "MesloLGS NF Bold Italic.ttf"; do
    [[ -f "$FONTS_DIR/$font" ]] || wget -qO "$FONTS_DIR/$font" "$FONT_BASE/${font// /%20}"
  done
  fc-cache -f "$FONTS_DIR"
  P10K_DIR="$REAL_HOME/.oh-my-zsh/custom/themes/powerlevel10k"
  [[ ! -d "$P10K_DIR" ]] && \
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/romkatv/powerlevel10k.git "$P10K_DIR"
  grep -q 'ZSH_THEME=' "$ZSHRC" 2>/dev/null \
    && sudo -u "$REAL_USER" sed -i \
        's/^ZSH_THEME=.*/ZSH_THEME="powerlevel10k\/powerlevel10k"/' "$ZSHRC" \
    || echo 'ZSH_THEME="powerlevel10k/powerlevel10k"' | \
        sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  success "Powerlevel10k listo"
fi

# ── GHOSTTY ───────────────────────────────────────────────────────────────────
if is_selected "ghostty"; then
  section "Ghostty"
  if ! cmd_exists ghostty; then
    TMP=$(mktemp /tmp/ghostty_XXXXXX.deb)
    wget -qO "$TMP" \
      "https://github.com/ghostty-org/ghostty/releases/latest/download/ghostty_amd64.deb" \
      && { sudo dpkg -i "$TMP" || sudo apt-get install -f -y; } \
      || warn "Ghostty: descarga fallida — instalar desde https://ghostty.org"
    rm -f "$TMP"
  fi
  success "Ghostty instalado"
fi

# ── TMUX ──────────────────────────────────────────────────────────────────────
if is_selected "tmux"; then
  section "tmux"
  apt_install tmux
  TPM_DIR="$REAL_HOME/.tmux/plugins/tpm"
  [[ ! -d "$TPM_DIR" ]] && \
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/tmux-plugins/tpm "$TPM_DIR"
  TMUX_CONF="$REAL_HOME/.tmux.conf"
  if [[ ! -f "$TMUX_CONF" ]]; then
    sudo -u "$REAL_USER" tee "$TMUX_CONF" > /dev/null << 'TMUXEOF'
unbind C-b
set -g prefix C-a
bind C-a send-prefix
set -g default-terminal "screen-256color"
set -ga terminal-overrides ",*256col*:Tc"
set -g mouse on
set -g base-index 1
set -g pane-base-index 1
set -g renumber-windows on
set -g status-style bg=colour235,fg=colour136
set -g status-left '#[fg=green](#S) '
set -g status-right '#[fg=yellow]%H:%M#[default]'
bind | split-window -h -c "#{pane_current_path}"
bind - split-window -v -c "#{pane_current_path}"
bind h select-pane -L
bind j select-pane -D
bind k select-pane -U
bind l select-pane -R
bind r source-file ~/.tmux.conf \; display "Config recargada"
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-sensible'
set -g @plugin 'tmux-plugins/tmux-resurrect'
run '~/.tmux/plugins/tpm/tpm'
TMUXEOF
  fi
  success "tmux instalado con TPM y config lista"
fi

# ── FZF ───────────────────────────────────────────────────────────────────────
if is_selected "fzf"; then
  section "fzf"
  if [[ ! -d "$REAL_HOME/.fzf" ]]; then
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/junegunn/fzf.git "$REAL_HOME/.fzf"
    sudo -u "$REAL_USER" "$REAL_HOME/.fzf/install" \
      --all --no-bash --no-fish 2>>"$LOGFILE"
  fi
  success "fzf listo (Ctrl+R, Ctrl+T, Alt+C en zsh)"
fi

# ── ZOXIDE ────────────────────────────────────────────────────────────────────
if is_selected "zoxide"; then
  section "zoxide"
  if ! cmd_exists zoxide; then
    curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh \
      | sudo -u "$REAL_USER" bash 2>>"$LOGFILE"
  fi
  grep -q 'zoxide' "$ZSHRC" 2>/dev/null || \
    echo 'eval "$(zoxide init zsh)"' | sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  success "zoxide instalado (usa 'z nombre' para navegar)"
fi

# ── NEOVIM ────────────────────────────────────────────────────────────────────
if is_selected "nvim"; then
  section "Neovim"
  if ! cmd_exists nvim; then
    sudo add-apt-repository -y ppa:neovim-ppa/stable
    sudo apt-get update -qq
    apt_install neovim
  fi
  success "Neovim: $(nvim --version | head -1)"
fi

# ── LAZYVIM ───────────────────────────────────────────────────────────────────
if is_selected "lazyvim"; then
  section "LazyVim"
  NVIM_CONFIG="$REAL_HOME/.config/nvim"
  if [[ ! -d "$NVIM_CONFIG" ]]; then
    apt_install ripgrep fd-find
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/LazyVim/starter "$NVIM_CONFIG" 2>>"$LOGFILE"
    rm -rf "$NVIM_CONFIG/.git"
    sudo chown -R "$REAL_USER:$REAL_USER" "$NVIM_CONFIG"
    success "LazyVim listo — plugins se descargan en el primer arranque de nvim"
  else
    warn "~/.config/nvim ya existe, no se sobreescribe"
  fi
fi

# ── VSCODE ────────────────────────────────────────────────────────────────────
if is_selected "vscode"; then
  section "VS Code"
  if ! cmd_exists code; then
    wget -qO- https://packages.microsoft.com/keys/microsoft.asc \
      | gpg --dearmor \
      | sudo tee /usr/share/keyrings/packages.microsoft.gpg > /dev/null
    echo "deb [arch=amd64,arm64,armhf signed-by=/usr/share/keyrings/packages.microsoft.gpg] \
      https://packages.microsoft.com/repos/code stable main" \
      | sudo tee /etc/apt/sources.list.d/vscode.list > /dev/null
    sudo apt-get update -qq
    apt_install code
  fi
  success "VS Code: $(code --version | head -1)"
fi

# ── GOOGLE ANTIGRAVITY ────────────────────────────────────────────────────────
if is_selected "antigravity"; then
  section "Google Antigravity IDE"
  if ! cmd_exists antigravity; then
    sudo mkdir -p /etc/apt/keyrings
    curl -fsSL https://us-central1-apt.pkg.dev/doc/repo-signing-key.gpg \
      | sudo gpg --dearmor -o /etc/apt/keyrings/antigravity-repo-key.gpg
    echo "deb [signed-by=/etc/apt/keyrings/antigravity-repo-key.gpg] \
https://us-central1-apt.pkg.dev/projects/antigravity-auto-updater-dev/ antigravity-debian main" \
      | sudo tee /etc/apt/sources.list.d/antigravity.list > /dev/null
    sudo apt-get update -qq
    apt_install antigravity
  fi
  success "Google Antigravity IDE instalado"
fi

# ── LSD ───────────────────────────────────────────────────────────────────────
if is_selected "lsd"; then
  section "lsd"
  if ! cmd_exists lsd; then
    LSD_VER=$(curl -s https://api.github.com/repos/lsd-rs/lsd/releases/latest \
      | jq -r '.tag_name' | tr -d 'v')
    TMP=$(mktemp /tmp/lsd_XXXXXX.deb)
    wget -qO "$TMP" \
      "https://github.com/lsd-rs/lsd/releases/download/v${LSD_VER}/lsd_${LSD_VER}_amd64.deb"
    sudo dpkg -i "$TMP"; rm -f "$TMP"
  fi
  success "lsd: $(lsd --version)"
fi

# ── BAT ───────────────────────────────────────────────────────────────────────
if is_selected "bat"; then
  section "bat"
  cmd_exists bat || cmd_exists batcat || apt_install bat
  cmd_exists batcat && ! cmd_exists bat && \
    sudo ln -sf "$(which batcat)" /usr/local/bin/bat
  success "bat: $(bat --version 2>/dev/null || batcat --version)"
fi

# ── RIPGREP ───────────────────────────────────────────────────────────────────
if is_selected "ripgrep"; then
  section "ripgrep"
  cmd_exists rg || apt_install ripgrep
  success "ripgrep: $(rg --version | head -1)"
fi

# ── FD ────────────────────────────────────────────────────────────────────────
if is_selected "fd"; then
  section "fd"
  cmd_exists fd || cmd_exists fdfind || apt_install fd-find
  cmd_exists fdfind && ! cmd_exists fd && \
    sudo ln -sf "$(which fdfind)" /usr/local/bin/fd
  success "fd instalado"
fi

# ── DELTA ─────────────────────────────────────────────────────────────────────
if is_selected "delta"; then
  section "delta"
  if ! cmd_exists delta; then
    DELTA_VER=$(curl -s https://api.github.com/repos/dandavison/delta/releases/latest \
      | jq -r '.tag_name')
    TMP=$(mktemp /tmp/delta_XXXXXX.deb)
    wget -qO "$TMP" \
      "https://github.com/dandavison/delta/releases/download/${DELTA_VER}/git-delta_${DELTA_VER}_amd64.deb"
    sudo dpkg -i "$TMP"; rm -f "$TMP"
  fi
  sudo -u "$REAL_USER" git config --global core.pager delta
  sudo -u "$REAL_USER" git config --global interactive.diffFilter "delta --color-only"
  sudo -u "$REAL_USER" git config --global delta.navigate true
  sudo -u "$REAL_USER" git config --global delta.side-by-side true
  success "delta instalado y configurado en git"
fi

# ── DUST ──────────────────────────────────────────────────────────────────────
if is_selected "dust"; then
  section "dust"
  if ! cmd_exists dust; then
    DUST_VER=$(curl -s https://api.github.com/repos/bootandy/dust/releases/latest \
      | jq -r '.tag_name' | tr -d 'v')
    TMP=$(mktemp /tmp/dust_XXXXXX.tar.gz)
    wget -qO "$TMP" \
      "https://github.com/bootandy/dust/releases/download/v${DUST_VER}/dust-v${DUST_VER}-x86_64-unknown-linux-musl.tar.gz"
    tar -xzf "$TMP" -C /tmp/
    sudo mv "/tmp/dust-v${DUST_VER}-x86_64-unknown-linux-musl/dust" /usr/local/bin/
    rm -rf "$TMP" "/tmp/dust-v${DUST_VER}-x86_64-unknown-linux-musl"
  fi
  success "dust: $(dust --version)"
fi

# ── PROCS ─────────────────────────────────────────────────────────────────────
if is_selected "procs"; then
  section "procs"
  if ! cmd_exists procs; then
    PROCS_VER=$(curl -s https://api.github.com/repos/dalance/procs/releases/latest \
      | jq -r '.tag_name' | tr -d 'v')
    TMP=$(mktemp /tmp/procs_XXXXXX.zip)
    wget -qO "$TMP" \
      "https://github.com/dalance/procs/releases/download/v${PROCS_VER}/procs-v${PROCS_VER}-x86_64-linux.zip"
    unzip -qo "$TMP" -d /tmp/procs_extract/
    sudo mv /tmp/procs_extract/procs /usr/local/bin/
    rm -rf "$TMP" /tmp/procs_extract/
  fi
  success "procs: $(procs --version)"
fi

# ── BTOP ──────────────────────────────────────────────────────────────────────
if is_selected "btop"; then
  section "btop"
  cmd_exists btop || apt_install btop
  success "btop instalado"
fi

# ── RANGER ────────────────────────────────────────────────────────────────────
if is_selected "ranger"; then
  section "Ranger"
  apt_install ranger w3m w3m-img highlight atool poppler-utils mediainfo
  sudo -u "$REAL_USER" ranger --copy-config=all 2>/dev/null || true
  RANGER_RC="$REAL_HOME/.config/ranger/rc.conf"
  if [[ -f "$RANGER_RC" ]]; then
    sudo -u "$REAL_USER" sed -i \
      -e 's/^set preview_images false/set preview_images true/' \
      -e 's/^set preview_images_method.*/set preview_images_method w3m/' \
      -e 's/^set show_hidden false/set show_hidden true/' \
      "$RANGER_RC"
  fi
  success "Ranger instalado con previsualización"
fi

# ── GITHUB CLI ────────────────────────────────────────────────────────────────
if is_selected "gh"; then
  section "GitHub CLI"
  if ! cmd_exists gh; then
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
    sudo chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) \
      signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] \
      https://cli.github.com/packages stable main" \
      | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
    sudo apt-get update -qq
    apt_install gh
  fi
  success "gh: $(gh --version | head -1)"
fi

# ── LAZYGIT ───────────────────────────────────────────────────────────────────
if is_selected "lazygit"; then
  section "lazygit"
  if ! cmd_exists lazygit; then
    LG_VER=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest \
      | jq -r '.tag_name' | tr -d 'v')
    TMP=$(mktemp /tmp/lazygit_XXXXXX.tar.gz)
    wget -qO "$TMP" \
      "https://github.com/jesseduffield/lazygit/releases/download/v${LG_VER}/lazygit_${LG_VER}_Linux_x86_64.tar.gz"
    tar -xzf "$TMP" -C /tmp/
    sudo mv /tmp/lazygit /usr/local/bin/
    rm -f "$TMP"
  fi
  success "lazygit: $(lazygit --version | head -1)"
fi

# ── OPENCODE ──────────────────────────────────────────────────────────────────
if is_selected "opencode"; then
  section "OpenCode"
  if ! cmd_exists opencode; then
    curl -fsSL https://opencode.ai/install | bash 2>>"$LOGFILE" || {
      warn "Script oficial falló, intentando vía npm..."
      export NVM_DIR="$REAL_HOME/.nvm"
      [[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"
      npm install -g opencode-ai 2>>"$LOGFILE"
    }
  fi
  success "OpenCode instalado — 'opencode' en cualquier proyecto"
fi

# ── OLLAMA ────────────────────────────────────────────────────────────────────
if is_selected "ollama"; then
  section "Ollama"
  if ! cmd_exists ollama; then
    curl -fsSL https://ollama.com/install.sh | sh 2>>"$LOGFILE"
  fi
  sudo systemctl enable --now ollama 2>/dev/null || true
  success "Ollama instalado — 'ollama pull llama3.2' para bajar un modelo"
fi

# ── RUST ──────────────────────────────────────────────────────────────────────
if is_selected "rust"; then
  section "Rust"
  if ! cmd_exists rustup; then
    sudo -u "$REAL_USER" bash -c \
      'curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path'
  fi
  grep -q 'cargo/bin' "$ZSHRC" 2>/dev/null || \
    echo 'export PATH="$HOME/.cargo/bin:$PATH"' | \
      sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  success "Rust: $("$REAL_HOME/.cargo/bin/rustc" --version 2>/dev/null || echo 'ver tras relogin')"
fi

# ── NODE.JS (NVM) ─────────────────────────────────────────────────────────────
if is_selected "nvm"; then
  section "Node.js vía nvm"
  NVM_DIR="$REAL_HOME/.nvm"
  if [[ ! -d "$NVM_DIR" ]]; then
    sudo -u "$REAL_USER" bash -c \
      'curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/HEAD/install.sh | bash'
  fi
  if ! grep -q 'NVM_DIR' "$ZSHRC" 2>/dev/null; then
    cat >> "$ZSHRC" << 'NVMEOF'

# nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
NVMEOF
    sudo chown "$REAL_USER:$REAL_USER" "$ZSHRC"
  fi
  export NVM_DIR="$NVM_DIR"
  [[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"
  sudo -u "$REAL_USER" bash -c \
    'export NVM_DIR="$HOME/.nvm"; source "$NVM_DIR/nvm.sh"; nvm install --lts; nvm alias default lts/*'
  success "Node.js LTS instalado vía nvm"
fi

# ── BUN ───────────────────────────────────────────────────────────────────────
if is_selected "bun"; then
  section "Bun"
  [[ ! -x "$REAL_HOME/.bun/bin/bun" ]] && \
    sudo -u "$REAL_USER" bash -c 'curl -fsSL https://bun.sh/install | bash'
  grep -q '.bun/bin' "$ZSHRC" 2>/dev/null || \
    echo 'export BUN_INSTALL="$HOME/.bun"; export PATH="$BUN_INSTALL/bin:$PATH"' | \
      sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  success "Bun: $("$REAL_HOME/.bun/bin/bun" --version 2>/dev/null || echo 'ver tras relogin')"
fi

# ── PYTHON + STACK IA ─────────────────────────────────────────────────────────
if is_selected "python"; then
  section "Python + Stack de IA/ML"
  apt_install python3 python3-pip python3-venv python3-dev
  grep -q '\.local/bin' "$ZSHRC" 2>/dev/null || \
    echo 'export PATH="$HOME/.local/bin:$PATH"' | \
      sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  sudo -u "$REAL_USER" pip3 install --user --upgrade \
    pip numpy pandas matplotlib seaborn scikit-learn \
    transformers openai anthropic \
    jupyter notebook ipykernel \
    python-dotenv requests httpx \
    2>>"$LOGFILE" || warn "Algunos paquetes Python fallaron"
  sudo -u "$REAL_USER" pip3 install --user \
    torch torchvision torchaudio \
    --index-url https://download.pytorch.org/whl/cpu \
    2>>"$LOGFILE" || warn "PyTorch CPU falló"
  sudo -u "$REAL_USER" python3 -m ipykernel install --user --name base 2>/dev/null || true
  success "Python $(python3 --version) + stack IA"
fi

# ── UV ────────────────────────────────────────────────────────────────────────
if is_selected "uv"; then
  section "uv"
  if ! cmd_exists uv; then
    curl -LsSf https://astral.sh/uv/install.sh | sudo -u "$REAL_USER" sh 2>>"$LOGFILE"
  fi
  success "uv: $(uv --version 2>/dev/null || echo 'ver tras relogin')"
fi

# ── DOCKER + COMPOSE ──────────────────────────────────────────────────────────
if is_selected "docker"; then
  section "Docker + Docker Compose"
  if ! cmd_exists docker; then
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
      | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
      https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
      | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
    sudo apt-get update -qq
    apt_install docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin
  fi
  groups "$REAL_USER" | grep -q docker || sudo usermod -aG docker "$REAL_USER"
  sudo systemctl enable --now docker
  success "Docker: $(docker --version)"
  success "Docker Compose: $(docker compose version)"
fi

# ── LAZYDOCKER ────────────────────────────────────────────────────────────────
if is_selected "lazydocker"; then
  section "lazydocker"
  if ! cmd_exists lazydocker; then
    curl -sSfL \
      https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh \
      | bash 2>>"$LOGFILE"
  fi
  success "lazydocker instalado"
fi

# ── K9S ───────────────────────────────────────────────────────────────────────
if is_selected "k9s"; then
  section "k9s"
  if ! cmd_exists k9s; then
    K9S_VER=$(curl -s https://api.github.com/repos/derailed/k9s/releases/latest \
      | jq -r '.tag_name')
    TMP=$(mktemp /tmp/k9s_XXXXXX.tar.gz)
    wget -qO "$TMP" \
      "https://github.com/derailed/k9s/releases/download/${K9S_VER}/k9s_Linux_amd64.tar.gz"
    tar -xzf "$TMP" -C /tmp/
    sudo mv /tmp/k9s /usr/local/bin/
    rm -f "$TMP"
  fi
  success "k9s instalado"
fi

# ── DOTLY ─────────────────────────────────────────────────────────────────────
if is_selected "dotly"; then
  section "dotly (CodelyTV)"
  DOTLY_DIR="$REAL_HOME/.dotly"
  if [[ ! -d "$DOTLY_DIR" ]]; then
    sudo -u "$REAL_USER" git clone --depth=1 \
      https://github.com/CodelyTV/dotly "$DOTLY_DIR"
    info "dotly clonado → DOTFILES_PATH=~/.dotfiles bash ~/.dotly/installer"
  else
    success "dotly ya estaba presente"
  fi
fi

# ── GOOGLE CHROME ─────────────────────────────────────────────────────────────
if is_selected "chrome"; then
  section "Google Chrome"
  if ! cmd_exists google-chrome && ! cmd_exists google-chrome-stable; then
    TMP=$(mktemp /tmp/chrome_XXXXXX.deb)
    wget -qO "$TMP" \
      "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
    sudo dpkg -i "$TMP" || sudo apt-get install -f -y
    rm -f "$TMP"
  fi
  success "Google Chrome instalado"
fi

# ── ALIASES ───────────────────────────────────────────────────────────────────
section "Aliases y .zshrc"

if ! grep -q '# setup-aliases' "$ZSHRC" 2>/dev/null; then
  {
    echo ""
    echo "# setup-aliases ─────────────────────────────"
    is_selected "lsd"        && echo "alias ls='lsd'"
    is_selected "lsd"        && echo "alias ll='lsd -lA'"
    is_selected "lsd"        && echo "alias lt='lsd --tree'"
    is_selected "bat"        && echo "alias cat='bat --paging=never'"
    is_selected "nvim"       && echo "alias vim='nvim'"
    is_selected "nvim"       && echo "alias vi='nvim'"
    is_selected "git"        && echo "alias g='git'"
    is_selected "docker"     && echo "alias dc='docker compose'"
    is_selected "python"     && echo "alias python='python3'"
    is_selected "ranger"     && echo "alias r='ranger'"
    is_selected "lazygit"    && echo "alias lg='lazygit'"
    is_selected "lazydocker" && echo "alias ldo='lazydocker'"
    is_selected "ripgrep"    && echo "alias grep='rg'"
    is_selected "fd"         && echo "alias find='fd'"
    is_selected "dust"       && echo "alias du='dust'"
    is_selected "procs"      && echo "alias ps='procs'"
    is_selected "btop"       && echo "alias top='btop'"
    is_selected "tmux"       && echo "alias t='tmux'"
    is_selected "opencode"   && echo "alias oc='opencode'"
    echo "# ────────────────────────────────────────────"
  } | sudo -u "$REAL_USER" tee -a "$ZSHRC" > /dev/null
  sudo chown "$REAL_USER:$REAL_USER" "$ZSHRC"
fi
success "Aliases añadidos a .zshrc"

# ── LIMPIEZA ──────────────────────────────────────────────────────────────────
sudo apt-get autoremove -y
sudo apt-get clean

# ══════════════════════════════════════════════════════════════════════════════
#  RESUMEN FINAL
# ══════════════════════════════════════════════════════════════════════════════
clear
echo -e "${BG_CYAN}${R}${BOLD}"
printf '%s\n' \
  "  ╔══════════════════════════════════════════════════════════════════╗  " \
  "  ║                  ✅  INSTALACIÓN COMPLETADA                      ║  " \
  "  ╚══════════════════════════════════════════════════════════════════╝  "
echo -e "${RESET}\n"

echo -e "${G}${BOLD}Herramientas instaladas:${RESET}"
print_ver() {
  local bin="$1" label="$2" vcmd="$3"
  cmd_exists "$bin" && \
    printf "  ${G}✓${RESET}  ${W}%-18s${RESET}  ${DIM}%s${RESET}\n" \
      "$label" "$(eval "$vcmd" 2>/dev/null | head -1 || echo 'instalado')"
}
print_ver git        "git"          "git --version"
print_ver gh         "gh"           "gh --version | head -1"
print_ver code       "vscode"       "code --version | head -1"
print_ver antigravity "antigravity"  "echo instalado"
print_ver nvim       "neovim"       "nvim --version | head -1"
print_ver tmux       "tmux"         "tmux -V"
print_ver fzf        "fzf"          "fzf --version"
print_ver zoxide     "zoxide"       "zoxide --version"
print_ver lsd        "lsd"          "lsd --version"
print_ver bat        "bat"          "bat --version"
print_ver rg         "ripgrep"      "rg --version | head -1"
print_ver fd         "fd"           "fd --version"
print_ver delta      "delta"        "delta --version"
print_ver dust       "dust"         "dust --version"
print_ver procs      "procs"        "procs --version"
print_ver btop       "btop"         "btop --version | head -1"
print_ver ranger     "ranger"       "ranger --version | head -1"
print_ver lazygit    "lazygit"      "lazygit --version | head -1"
print_ver lazydocker "lazydocker"   "lazydocker --version | head -1"
print_ver k9s        "k9s"          "k9s version --short | head -1"
print_ver docker     "docker"       "docker --version"
print_ver opencode   "opencode"     "opencode --version | head -1"
print_ver ollama     "ollama"       "ollama --version"
print_ver python3    "python"       "python3 --version"
print_ver uv         "uv"           "uv --version"
print_ver rustc      "rust"         "rustc --version"
[[ -x "$REAL_HOME/.bun/bin/bun" ]] && \
  printf "  ${G}✓${RESET}  ${W}%-18s${RESET}  ${DIM}%s${RESET}\n" \
    "bun" "$("$REAL_HOME/.bun/bin/bun" --version 2>/dev/null || echo 'instalado')"

echo -e "\n${Y}${BOLD}Pasos manuales:${RESET}"
echo -e "  ${C}1.${RESET} ${BOLD}Cierra sesión y vuelve a entrar${RESET} (docker + zsh como shell)"
echo -e "  ${C}2.${RESET} Abre terminal → ${BOLD}p10k configure${RESET} para el asistente visual"
echo -e "  ${C}3.${RESET} Cambia la fuente de tu terminal a ${BOLD}MesloLGS NF${RESET}"
is_selected "gh"          && echo -e "  ${C}4.${RESET} ${BOLD}gh auth login${RESET}"
is_selected "dotly"       && echo -e "  ${C}5.${RESET} ${BOLD}DOTFILES_PATH=~/.dotfiles bash ~/.dotly/installer${RESET}"
is_selected "antigravity" && echo -e "  ${C}6.${RESET} Abre ${BOLD}antigravity${RESET} → inicia sesión con Gmail"
is_selected "opencode"    && echo -e "  ${C}7.${RESET} En tu proyecto: ${BOLD}opencode${RESET} → ${BOLD}/connect${RESET} para añadir API key"
is_selected "ollama"      && echo -e "  ${C}8.${RESET} Baja un modelo: ${BOLD}ollama pull llama3.2${RESET}"
is_selected "tmux"        && echo -e "  ${C}9.${RESET} Instala plugins tmux: abre tmux → ${BOLD}Ctrl+a I${RESET}"
echo ""

[[ -s "$LOGFILE" ]] && \
  warn "Hubo advertencias durante la instalación. Revisa: ${BOLD}$LOGFILE${RESET}"

exit 0
