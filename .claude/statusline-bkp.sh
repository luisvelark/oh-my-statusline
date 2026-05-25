#!/bin/bash

# ─────────────────────────────────────────────
# Claude Code Statusline
# 📁 proyecto | 🌿 rama | 🧠 modelo (effort emoji) | modo | 📊 barra%
# ─────────────────────────────────────────────

input=$(cat)

# ── Extraer todos los campos via python3 (evita bugs de unicode/seq en bash) ──
read -r MODEL PROJECT EFFORT STYLE CTX_TOKENS CTX_SIZE CTX_PCT_RAW < <(
  python3 - "$input" << 'PYEOF'
import json, sys

try:
    d = json.loads(sys.argv[1])
except Exception:
    print("? ? ? ? 0 200000 null")
    sys.exit(0)

model  = d.get('model', {}).get('display_name') or d.get('model', {}).get('id') or '?'
proj   = (d.get('workspace', {}).get('project_dir') or
          d.get('workspace', {}).get('current_dir') or
          d.get('cwd') or '?')
effort = d.get('effort', {}).get('level') or '?'
style  = d.get('output_style', {}).get('name') or '?'
ctx    = d.get('context_window', {})
tokens = ctx.get('total_input_tokens') or 0
size   = ctx.get('context_window_size') or 200000
pct    = ctx.get('used_percentage')
pct    = pct if pct is not None else 'null'

# Los campos no pueden tener espacios (usamos | como IFS alternativo)
print(f"{model}|{proj}|{effort}|{style}|{tokens}|{size}|{pct}")
PYEOF
)

# Separar por | (los campos pueden tener espacios internos si los hubiera)
IFS='|' read -r MODEL PROJECT EFFORT STYLE CTX_TOKENS CTX_SIZE CTX_PCT_RAW <<< \
  "$(python3 - "$input" << 'PYEOF'
import json, sys
try:
    d = json.loads(sys.argv[1])
except:
    print("?|?|?|?|0|200000|null")
    sys.exit(0)
model  = d.get('model',{}).get('display_name') or d.get('model',{}).get('id') or '?'
proj   = (d.get('workspace',{}).get('project_dir') or
          d.get('workspace',{}).get('current_dir') or d.get('cwd') or '?')
effort = d.get('effort',{}).get('level') or '?'
style  = d.get('output_style',{}).get('name') or '?'
ctx    = d.get('context_window',{})
tokens = ctx.get('total_input_tokens') or 0
size   = ctx.get('context_window_size') or 200000
pct    = ctx.get('used_percentage')
pct    = pct if pct is not None else 'null'
print(f"{model}|{proj}|{effort}|{style}|{tokens}|{size}|{pct}")
PYEOF
)"

# ── Nombre corto del proyecto ──────────────────────────────────────────────
PROJECT_NAME="${PROJECT##*/}"

# ── Rama git ───────────────────────────────────────────────────────────────
GIT_BRANCH=$(git -C "$PROJECT" branch --show-current 2>/dev/null)
[[ -z "$GIT_BRANCH" ]] && GIT_BRANCH="—"

# ── Porcentaje de contexto + barra (todo en python3, sin bugs de unicode) ──
read -r CTX_PCT BAR_BLOCKS EMPTY_BLOCKS BAR_COLOR_CODE < <(
  python3 - "$CTX_PCT_RAW" "$CTX_TOKENS" "$CTX_SIZE" << 'PYEOF'
import sys

pct_raw, tokens, size = sys.argv[1], sys.argv[2], sys.argv[3]

if pct_raw == 'null':
    try:
        pct = round((int(tokens) / int(size)) * 100)
    except:
        pct = 0
else:
    try:
        pct = round(float(pct_raw))
    except:
        pct = 0

pct = max(0, min(100, pct))
filled = round(pct / 10)
filled = max(0, min(10, filled))
empty  = 10 - filled

bar_blocks   = '█' * filled
empty_blocks = '░' * empty

if pct >= 85:
    color_code = '31'   # rojo
elif pct >= 60:
    color_code = '33'   # amarillo
else:
    color_code = '32'   # verde

print(f"{pct}|{bar_blocks}|{empty_blocks}|{color_code}")
PYEOF
)
IFS='|' read -r CTX_PCT BAR_BLOCKS EMPTY_BLOCKS BAR_COLOR_CODE <<< \
  "$(python3 - "$CTX_PCT_RAW" "$CTX_TOKENS" "$CTX_SIZE" << 'PYEOF'
import sys
pct_raw,tokens,size=sys.argv[1],sys.argv[2],sys.argv[3]
if pct_raw=='null':
    try: pct=round((int(tokens)/int(size))*100)
    except: pct=0
else:
    try: pct=round(float(pct_raw))
    except: pct=0
pct=max(0,min(100,pct))
filled=max(0,min(10,round(pct/10)))
empty=10-filled
color='31' if pct>=85 else '33' if pct>=60 else '32'
print(f"{pct}|{'█'*filled}|{'░'*empty}|{color}")
PYEOF
)"

CTX_PCT=${CTX_PCT:-0}
BAR_COLOR_CODE=${BAR_COLOR_CODE:-32}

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

# ── Debug ──────────────────────────────────────────────────────────────────
if [[ "$1" == "--debug" ]]; then
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
  SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
  echo "$TIMESTAMP: $input" >> "$SCRIPT_DIR/statusline.log"
fi

# ── Output ─────────────────────────────────────────────────────────────────
printf "📁 %s | 🌿 %s | \033[94m\033[1m🧠 %s\033[0m (%s %s) | %s %s | 📊 \033[%sm%s%s\033[0m %s%%\n" \
  "$PROJECT_NAME" \
  "$GIT_BRANCH" \
  "$MODEL" \
  "$EFFORT" "$EFFORT_EMOJI" \
  "$STYLE_EMOJI" "$STYLE_LABEL" \
  "$BAR_COLOR_CODE" "$BAR_BLOCKS" "$EMPTY_BLOCKS" \
  "$CTX_PCT"