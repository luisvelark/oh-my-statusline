#!/bin/bash

# ─────────────────────────────────────────────────────────────────────────────
# Claude Code Statusline — requiere jq
#
# Instalar jq:
#   Linux:  sudo apt install jq   /  sudo dnf install jq  /  sudo pacman -S jq
#   macOS:  brew install jq
#   WSL2:   sudo apt install jq
# ─────────────────────────────────────────────────────────────────────────────

input=$(cat)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="$SCRIPT_DIR/statusline.log"

# ── Verificar jq ───────────────────────────────────────────────────────────
if ! command -v jq &>/dev/null; then
  printf "⚠️  statusline: jq no instalado.\n"
  printf "   Linux/WSL2: sudo apt install jq\n"
  printf "   macOS:      brew install jq\n"
  exit 1
fi

# ── Debug ──────────────────────────────────────────────────────────────────
if [[ "$1" == "--debug" ]]; then
  echo "$(date '+%Y-%m-%d %H:%M:%S'): $input" >> "$LOG_FILE"
fi

# ── Extraer campos ─────────────────────────────────────────────────────────
MODEL=$(jq -r '.model.display_name // .model.id // "?"'                              <<< "$input")
PROJECT=$(jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // "?"'   <<< "$input")
EFFORT=$(jq -r '.effort.level // "?"'                                                <<< "$input")
STYLE=$(jq -r '.output_style.name // "?"'                                            <<< "$input")
CTX_TOKENS=$(jq -r '.context_window.total_input_tokens // 0'                        <<< "$input")
CTX_SIZE=$(jq -r '.context_window.context_window_size // 200000'                    <<< "$input")
CTX_PCT=$(jq -r '.context_window.used_percentage // "null"'                         <<< "$input")
COST=$(jq -r '.cost.total_cost_usd // 0'                                            <<< "$input")
TRANSCRIPT_PATH=$(jq -r '.transcript_path // "null"'                                <<< "$input")

PROJECT_NAME="${PROJECT##*/}"

# ── Rama git ───────────────────────────────────────────────────────────────
GIT_BRANCH=$(git -C "$PROJECT" branch --show-current 2>/dev/null)
[[ -z "$GIT_BRANCH" ]] && GIT_BRANCH="—"

# ── Porcentaje de contexto ─────────────────────────────────────────────────
if [[ "$CTX_PCT" == "null" ]]; then
  # Calcular desde tokens si used_percentage no está disponible
  CTX_PCT=$(jq -n "
    ($CTX_TOKENS | tonumber) as \$t |
    ($CTX_SIZE   | tonumber) as \$s |
    if \$s > 0 then ((\$t / \$s) * 100 | round) else 0 end
  " 2>/dev/null)
fi
CTX_PCT=${CTX_PCT:-0}

# ── Barra de progreso (10 bloques) ─────────────────────────────────────────
FILLED=$(jq -n "[$CTX_PCT, 0] | max | [., 100] | min | . / 10 | round" 2>/dev/null)
FILLED=${FILLED:-0}
EMPTY=$((10 - FILLED))

BAR_BLOCKS=$(printf '█%.0s' $(seq 1 "$FILLED"))
EMPTY_BLOCKS=$(printf '░%.0s' $(seq 1 "$EMPTY"))
# Corrección unicode: bash cuenta bytes no caracteres — usar jq para construir la barra
BAR_BLOCKS=$(jq -rn "[range($FILLED)] | map(\"█\") | join(\"\")"   2>/dev/null)
EMPTY_BLOCKS=$(jq -rn "[range($EMPTY)]  | map(\"░\") | join(\"\")"   2>/dev/null)

if   [[ $CTX_PCT -ge 85 ]]; then BAR_COLOR="31"   # rojo
elif [[ $CTX_PCT -ge 60 ]]; then BAR_COLOR="33"   # amarillo
else                              BAR_COLOR="32"   # verde
fi

# ── Costo formateado ───────────────────────────────────────────────────────
COST_FMT=$(jq -rn "$COST | . * 1000 | round | . / 1000 | tostring |
  if test(\"\\\\.\") then
    split(\".\") | .[0] + \".\" + (.[1] + \"000\")[0:3]
  else
    . + \".000\"
  end" 2>/dev/null)
[[ -z "$COST_FMT" ]] && COST_FMT="0.000"

# ── Emojis por effort ──────────────────────────────────────────────────────
case "${EFFORT,,}" in
  low)    EFFORT_EMOJI="🐢" ;;
  medium) EFFORT_EMOJI="⚡" ;;
  high)   EFFORT_EMOJI="🔥" ;;
  max)    EFFORT_EMOJI="💥" ;;
  *)      EFFORT_EMOJI="❓" ;;
esac

# ── Emoji + label por output_style ────────────────────────────────────────
case "${STYLE,,}" in
  default)   STYLE_EMOJI="🔄" ; STYLE_LABEL="default"   ;;
  plan)      STYLE_EMOJI="📋" ; STYLE_LABEL="plan"      ;;
  auto)      STYLE_EMOJI="🤖" ; STYLE_LABEL="auto"      ;;
  proactive) STYLE_EMOJI="🚀" ; STYLE_LABEL="proactive" ;;
  *)         STYLE_EMOJI="🎨" ; STYLE_LABEL="$STYLE"    ;;
esac

# ── Último prompt del transcript ───────────────────────────────────────────
LAST_PROMPT="—"
SESSION_FILE=""
[[ -f "$TRANSCRIPT_PATH" ]] && SESSION_FILE="$TRANSCRIPT_PATH"
if [[ -z "$SESSION_FILE" ]]; then
  SESSION_FILE=$(find "$HOME/.claude/projects" -type f -name "*.jsonl" \
    -exec stat -c '%Y %n' {} + 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
fi
if [[ -f "$SESSION_FILE" ]]; then
  LAST_PROMPT=$(
    tail -n 100 "$SESSION_FILE" 2>/dev/null \
    | jq -r 'select(.type == "user")
        | .message.content
        | select(. != null and (test("<local-command-caveat>") | not))
        | if test("<command-message>") then
            capture("<command-message>(?P<t>.*?)</command-message>"; "s").t
          else . end' 2>/dev/null \
    | tail -1 \
    | tr '\n' ' ' \
    | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' \
    | cut -c1-80
  )
  [[ ${#LAST_PROMPT} -eq 80 ]] && LAST_PROMPT="${LAST_PROMPT}..."
fi
[[ -z "$LAST_PROMPT" ]] && LAST_PROMPT="—"

# ── Colores ────────────────────────────────────────────────────────────────
R="\033[0m"
C_PROJ="\033[96m"          # cian brillante  → proyecto
C_GIT="\033[32m"           # verde           → rama git
C_MODEL="\033[94m\033[1m"  # azul + negrita  → modelo
C_EFFORT="\033[37m"        # gris blanco     → effort
C_MODE="\033[95m"          # magenta         → modo
C_CTX="\033[36m"           # cian tenue      → "contexto"
C_COST="\033[33m"          # amarillo dorado → costo
C_PROMPT="\033[90m"        # gris oscuro     → último prompt

# ── Output ─────────────────────────────────────────────────────────────────
printf "${C_PROJ}📁 %s${R} | ${C_GIT}🌿 %s${R} | ${C_MODEL}🧠 %s${R} ${C_EFFORT}(%s %s)${R} | ${C_MODE}%s %s${R} | ${C_CTX}📊 contexto${R} \033[%sm%s%s\033[0m %s%% | ${C_COST}💰 costo ~\$%s${R} (precios Anthropic)\n${C_PROMPT} └─💬 %s${R}\n" \
  "$PROJECT_NAME" \
  "$GIT_BRANCH" \
  "$MODEL" \
  "$EFFORT" "$EFFORT_EMOJI" \
  "$STYLE_EMOJI" "$STYLE_LABEL" \
  "$BAR_COLOR" "$BAR_BLOCKS" "$EMPTY_BLOCKS" \
  "$CTX_PCT" \
  "$COST_FMT" \
  "$LAST_PROMPT"