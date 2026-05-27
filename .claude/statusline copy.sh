#!/bin/bash

# ─────────────────────────────────────────────
# Claude Code Statusline
# 📁 proyecto | 🌿 rama | 🧠 modelo (effort) | modo | 📊 contexto barra% | 💰 costo
# ─────────────────────────────────────────────

input=$(cat)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="$SCRIPT_DIR/statusline.log"

# ── Debug ──────────────────────────────────────────────────────────────────
if [[ "$1" == "--debug" ]]; then
  echo "$(date '+%Y-%m-%d %H:%M:%S'): $input" >> "$LOG_FILE"
fi

# ── Extraer todos los campos en una llamada python3 ────────────────────────
PARSED=$(echo "$input" | python3 -c "
import json, sys
try:
    d = json.loads(sys.stdin.read())
except:
    print('?|?|?|?|0|200000|null|0|null')
    sys.exit(0)
model  = d.get('model',{}).get('display_name') or d.get('model',{}).get('id') or '?'
proj   = d.get('workspace',{}).get('project_dir') or d.get('workspace',{}).get('current_dir') or d.get('cwd') or '?'
effort = d.get('effort',{}).get('level') or '?'
style  = d.get('output_style',{}).get('name') or '?'
ctx    = d.get('context_window', {})
tokens = ctx.get('total_input_tokens') or 0
size   = ctx.get('context_window_size') or 200000
pct    = ctx.get('used_percentage')
pct    = str(pct) if pct is not None else 'null'
cost   = d.get('cost',{}).get('total_cost_usd') or 0
tpath  = d.get('transcript_path') or 'null'
print(f'{model}|{proj}|{effort}|{style}|{tokens}|{size}|{pct}|{cost}|{tpath}')
" 2>/dev/null)

IFS='|' read -r MODEL PROJECT EFFORT STYLE CTX_TOKENS CTX_SIZE CTX_PCT_RAW COST TRANSCRIPT_PATH \
  <<< "$PARSED"

[[ -z "$MODEL"      ]] && MODEL="?"
[[ -z "$PROJECT"    ]] && PROJECT="?"
[[ -z "$EFFORT"     ]] && EFFORT="?"
[[ -z "$STYLE"      ]] && STYLE="?"
[[ -z "$CTX_TOKENS" ]] && CTX_TOKENS=0
[[ -z "$CTX_SIZE"   ]] && CTX_SIZE=200000
[[ -z "$COST"       ]] && COST=0

PROJECT_NAME="${PROJECT##*/}"

# ── Rama git ───────────────────────────────────────────────────────────────
GIT_BRANCH=$(git -C "$PROJECT" branch --show-current 2>/dev/null)
[[ -z "$GIT_BRANCH" ]] && GIT_BRANCH="—"

# ── Barra de contexto ──────────────────────────────────────────────────────
BAR_DATA=$(CTX_PCT_VAL="$CTX_PCT_RAW" CTX_TOK="$CTX_TOKENS" CTX_SZ="$CTX_SIZE" \
  python3 -c "
import os
pct_raw = os.environ['CTX_PCT_VAL']
tokens  = int(os.environ['CTX_TOK'] or 0)
size    = int(os.environ['CTX_SZ']  or 200000)
if pct_raw == 'null':
    pct = round((tokens / size) * 100) if size > 0 else 0
else:
    try: pct = round(float(pct_raw))
    except: pct = 0
pct    = max(0, min(100, pct))
filled = max(0, min(10, round(pct / 10)))
empty  = 10 - filled
color  = '31' if pct >= 85 else '33' if pct >= 60 else '32'
print(f\"{pct}|{'█'*filled}|{'░'*empty}|{color}\")
" 2>/dev/null)

IFS='|' read -r CTX_PCT BAR_BLOCKS EMPTY_BLOCKS BAR_COLOR_CODE <<< "$BAR_DATA"
CTX_PCT=${CTX_PCT:-0}
BAR_COLOR_CODE=${BAR_COLOR_CODE:-32}

# ── Costo formateado ───────────────────────────────────────────────────────
COST_FMT=$(COST_VAL="$COST" python3 -c "
import os
print(f'{float(os.environ.get(\"COST_VAL\") or 0):.3f}')
" 2>/dev/null)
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
  LAST_PROMPT=$(tail -n 100 "$SESSION_FILE" 2>/dev/null | python3 -c "
import json, sys, re
prompts = []
for line in sys.stdin:
    line = line.strip()
    if not line: continue
    try:
        d = json.loads(line)
        if isinstance(d, dict) and d.get('type') == 'user':
            content = d.get('message', {}).get('content', '')
            if content and '<local-command-caveat>' not in content:
                if '<command-message>' in content:
                    m = re.search(r'<command-message>(.*?)</command-message>', content, re.DOTALL)
                    if m: content = m.group(1)
                prompts.append(content)
    except: pass
if prompts:
    last = prompts[-1].replace('\n', ' ').strip()
    print((last[:80] + '...') if len(last) > 80 else last)
" 2>/dev/null)
fi
[[ -z "$LAST_PROMPT" ]] && LAST_PROMPT="—"

# ── Colores ────────────────────────────────────────────────────────────────
R="\033[0m"
C_PROJ="\033[96m"         # cian brillante  → proyecto
C_GIT="\033[32m"          # verde           → rama git
C_MODEL="\033[94m\033[1m" # azul + negrita  → modelo
C_EFFORT="\033[37m"       # gris blanco     → effort
C_MODE="\033[95m"         # magenta         → modo
C_CTX="\033[36m"          # cian tenue      → "contexto"
C_COST="\033[33m"         # amarillo dorado → costo
C_PROMPT="\033[90m"       # gris oscuro     → último prompt

# ── Output ─────────────────────────────────────────────────────────────────
printf "${C_PROJ}📁 %s${R} | ${C_GIT}🌿 %s${R} | ${C_MODEL}🧠 %s${R} ${C_EFFORT}(%s %s)${R} | ${C_MODE}%s %s${R} | ${C_CTX}📊 contexto${R} \033[%sm%s%s\033[0m %s%% | ${C_COST}💰 costo ~\$%s${R} (precios Anthropic) \n${C_PROMPT} └─💬 %s${R}\n" \
  "$PROJECT_NAME" \
  "$GIT_BRANCH" \
  "$MODEL" \
  "$EFFORT" "$EFFORT_EMOJI" \
  "$STYLE_EMOJI" "$STYLE_LABEL" \
  "$BAR_COLOR_CODE" "$BAR_BLOCKS" "$EMPTY_BLOCKS" \
  "$CTX_PCT" \
  "$COST_FMT" \
  "$LAST_PROMPT"