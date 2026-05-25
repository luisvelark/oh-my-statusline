#!/bin/bash

# ─────────────────────────────────────────────
# Claude Code Statusline
# Formato: 📁 proyecto | 🌿 rama | 🧠 modelo (effort emoji) | modo emoji | 📊 barra%
# ─────────────────────────────────────────────

input=$(cat)

# ── Extraer campos con jq (si está) o python3 ──────────────────────────────
if command -v jq &>/dev/null; then
  MODEL=$(jq -r '.model.display_name // .model.id // "?"'                          <<< "$input")
  PROJECT=$(jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // "?"' <<< "$input")
  EFFORT=$(jq -r '.effort.level // "?"'                                             <<< "$input")
  STYLE=$(jq -r '.output_style.name // "?"'                                         <<< "$input")
  CTX_TOKENS=$(jq -r '.context_window.total_input_tokens // 0'                     <<< "$input")
  CTX_SIZE=$(jq -r '.context_window.context_window_size // 200000'                 <<< "$input")
  CTX_PCT=$(jq -r '.context_window.used_percentage // "null"'                      <<< "$input")
else
  MODEL=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('model',{}).get('display_name') or d.get('model',{}).get('id') or '?')
" "$input" 2>/dev/null)
  PROJECT=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('workspace',{}).get('project_dir') or d.get('workspace',{}).get('current_dir') or d.get('cwd') or '?')
" "$input" 2>/dev/null)
  EFFORT=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('effort',{}).get('level') or '?')
" "$input" 2>/dev/null)
  STYLE=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('output_style',{}).get('name') or '?')
" "$input" 2>/dev/null)
  CTX_TOKENS=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('context_window',{}).get('total_input_tokens') or 0)
" "$input" 2>/dev/null)
  CTX_SIZE=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
print(d.get('context_window',{}).get('context_window_size') or 200000)
" "$input" 2>/dev/null)
  CTX_PCT=$(python3 -c "
import json,sys
d=json.loads(sys.argv[1])
v=d.get('context_window',{}).get('used_percentage')
print(v if v is not None else 'null')
" "$input" 2>/dev/null)
fi

[[ -z "$MODEL"      ]] && MODEL="?"
[[ -z "$PROJECT"    ]] && PROJECT="?"
[[ -z "$EFFORT"     ]] && EFFORT="?"
[[ -z "$STYLE"      ]] && STYLE="?"
[[ -z "$CTX_TOKENS" ]] && CTX_TOKENS=0
[[ -z "$CTX_SIZE"   ]] && CTX_SIZE=200000

# ── Nombre corto del proyecto ──────────────────────────────────────────────
PROJECT_NAME="${PROJECT##*/}"

# ── Rama git ───────────────────────────────────────────────────────────────
GIT_BRANCH=$(git -C "$PROJECT" branch --show-current 2>/dev/null)
[[ -z "$GIT_BRANCH" ]] && GIT_BRANCH="—"

# ── Porcentaje de contexto ─────────────────────────────────────────────────
if [[ "$CTX_PCT" == "null" || -z "$CTX_PCT" ]]; then
  CTX_PCT=$(python3 -c "
t=int('${CTX_TOKENS}' or 0)
s=int('${CTX_SIZE}' or 200000)
print(round((t/s)*100) if s>0 else 0)
" 2>/dev/null)
fi
CTX_PCT=${CTX_PCT:-0}

# ── Barra de progreso (10 bloques) con color ───────────────────────────────
FILLED=$(python3 -c "print(max(0,min(10,round(${CTX_PCT}/10))))" 2>/dev/null)
FILLED=${FILLED:-0}
EMPTY=$((10 - FILLED))

BAR_BLOCKS=$(printf '█%.0s' $(seq 1 $FILLED 2>/dev/null) 2>/dev/null)
EMPTY_BLOCKS=$(printf '░%.0s' $(seq 1 $EMPTY 2>/dev/null) 2>/dev/null)
# fallback si seq falla
[[ ${#BAR_BLOCKS} -ne $FILLED ]]  && BAR_BLOCKS=$(python3 -c "print('█'*${FILLED})")
[[ ${#EMPTY_BLOCKS} -ne $EMPTY ]] && EMPTY_BLOCKS=$(python3 -c "print('░'*${EMPTY})")

if   [[ $CTX_PCT -ge 85 ]]; then BAR_COLOR="\033[31m"   # 🔴 crítico
elif [[ $CTX_PCT -ge 60 ]]; then BAR_COLOR="\033[33m"   # 🟡 advertencia
else                              BAR_COLOR="\033[32m"   # 🟢 normal
fi
RESET="\033[0m"

BAR="${BAR_COLOR}${BAR_BLOCKS}${EMPTY_BLOCKS}${RESET}"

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

# ── Debug: log del JSON recibido ───────────────────────────────────────────
if [[ "$1" == "--debug" ]]; then
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
  SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
  echo "$TIMESTAMP: $input" >> "$SCRIPT_DIR/statusline.log"
fi

# ── Output final ───────────────────────────────────────────────────────────
# 1. 📁 proyecto  2. 🌿 rama  3. 🧠 modelo (effort emoji)  4. modo  5. 📊 barra%
printf "📁 %s | 🌿 %s | \033[94m\033[1m🧠 %s\033[0m (%s %s) | %s %s | 📊 %b %s%%\n" \
  "$PROJECT_NAME" \
  "$GIT_BRANCH" \
  "$MODEL" \
  "$EFFORT" "$EFFORT_EMOJI" \
  "$STYLE_EMOJI" "$STYLE_LABEL" \
  "$BAR" \
  "$CTX_PCT"