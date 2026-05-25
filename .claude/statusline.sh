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
  # Extraer la ruta explícita del transcript para no adivinar carpetas
  TRANSCRIPT_PATH=$(jq -r '.transcript_path // "null"'                            <<< "$input")
else
  MODEL=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('model',{}).get('display_name') or d.get('model',{}).get('id') or '?')" "$input" 2>/dev/null)
  PROJECT=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('workspace',{}).get('project_dir') or d.get('workspace',{}).get('current_dir') or d.get('cwd') or '?')" "$input" 2>/dev/null)
  EFFORT=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('effort',{}).get('level') or '?')" "$input" 2>/dev/null)
  STYLE=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('output_style',{}).get('name') or '?')" "$input" 2>/dev/null)
  CTX_TOKENS=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('context_window',{}).get('total_input_tokens') or 0)" "$input" 2>/dev/null)
  CTX_SIZE=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('context_window',{}).get('context_window_size') or 200000)" "$input" 2>/dev/null)
  CTX_PCT=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); v=d.get('context_window',{}).get('used_percentage'); print(v if v is not None else 'null')" "$input" 2>/dev/null)
  TRANSCRIPT_PATH=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('transcript_path' or 'null'))" "$input" 2>/dev/null)
fi

[[ -z "$MODEL"      ]] && MODEL="?"
[[ -z "$PROJECT"    ]] && PROJECT="?"
[[ -z "$EFFORT"     ]] && EFFORT="?"
[[ -z "$STYLE"      ]] && STYLE="?"
[[ -z "$CTX_TOKENS" ]] && CTX_TOKENS=0
[[ -z "$CTX_SIZE"   ]] && CTX_SIZE=200000

# ── Manejo del Log de Respaldo Híbrido ─────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="$SCRIPT_DIR/statusline.log"

if [[ "$1" == "--debug" ]]; then
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
  echo "$TIMESTAMP: $input" >> "$LOG_FILE"
fi

# Si la entrada stdin vino vacía (ej. llamado asíncrono), recuperamos el JSON del log anterior
if [[ "$PROJECT" == "?" && -f "$LOG_FILE" ]]; then
  raw_line=$(tail -n 1 "$LOG_FILE")
  saved_input="{${raw_line#*\{}"
  if command -v jq &>/dev/null; then
    PROJECT=$(jq -r '.workspace.project_dir // "?"' <<< "$saved_input" 2>/dev/null)
    TRANSCRIPT_PATH=$(jq -r '.transcript_path // "null"' <<< "$saved_input" 2>/dev/null)
  else
    PROJECT=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('workspace',{}).get('project_dir', '?'))" "$saved_input" 2>/dev/null)
    TRANSCRIPT_PATH=$(python3 -c "import json,sys; d=json.loads(sys.argv[1]); print(d.get('transcript_path', 'null'))" "$saved_input" 2>/dev/null)
  fi
fi

# ── Nombre corto del proyecto ──────────────────────────────────────────────
PROJECT_NAME="${PROJECT##*/}"

# ── Rama git ───────────────────────────────────────────────────────────────
GIT_BRANCH=$(git -C "$PROJECT" branch --show-current 2>/dev/null)
[[ -z "$GIT_BRANCH" ]] && GIT_BRANCH="—"

# ── Porcentaje de contexto ─────────────────────────────────────────────────
if [[ "$CTX_PCT" == "null" || -z "$CTX_PCT" ]]; then
  CTX_PCT=$(python3 -c "t=int('${CTX_TOKENS}' or 0); s=int('${CTX_SIZE}' or 200000); print(round((t/s)*100) if s>0 else 0)" 2>/dev/null)
fi
CTX_PCT=${CTX_PCT:-0}

# ── Barra de progreso (10 bloques) con color ───────────────────────────────
FILLED=$(python3 -c "print(max(0,min(10,round(${CTX_PCT}/10))))" 2>/dev/null)
FILLED=${FILLED:-0}
EMPTY=$((10 - FILLED))

BAR_BLOCKS=$(printf '█%.0s' $(seq 1 $FILLED 2>/dev/null) 2>/dev/null)
EMPTY_BLOCKS=$(printf '░%.0s' $(seq 1 $EMPTY 2>/dev/null) 2>/dev/null)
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

# ── Obtener el ÚLTIMO PROMPT ingresado al chat (Corregido para Claude JSONL) ─
LAST_PROMPT=""

# Estrategia 1: Usar la ruta explícita provista por Claude de forma directa
if [[ -f "$TRANSCRIPT_PATH" ]]; then
  SESSION_FILE="$TRANSCRIPT_PATH"
else
  # Estrategia 2: Búsqueda recursiva en las subcarpetas si falla la ruta directa
  TRANSCRIPT_DIR="$HOME/.claude/projects"
  if [[ -d "$TRANSCRIPT_DIR" ]]; then
    SESSION_FILE=$(find "$TRANSCRIPT_DIR" -type f -name "*.jsonl" -exec stat -c '%Y %n' {} + 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-)
  fi
fi

# Si encontramos el archivo de sesión, extraemos el último mensaje real del usuario
if [[ -f "$SESSION_FILE" ]]; then
  LAST_PROMPT=$(tail -n 100 "$SESSION_FILE" 2>/dev/null | python3 -c "
import json, sys, re

prompts = []

for line in sys.stdin:
    line = line.strip()
    if not line: continue
    try:
        data = json.loads(line)
        
        # Validar si es una estructura válida del log enviado
        if isinstance(data, dict) and data.get('type') == 'user':
            msg_obj = data.get('message', {})
            content = msg_obj.get('content', '') if isinstance(msg_obj, dict) else ''
            
            if content:
                # 1. Ignorar advertencias del CLI interno (como el local-command-caveat)
                if '<local-command-caveat>' in content:
                    continue
                
                # 2. Si es un comando de sistema (como /clear), extraer el texto limpio entre tags
                if '<command-message>' in content:
                    match = re.search(r'<command-message>(.*?)</command-message>', content, re.DOTALL)
                    if match:
                        content = match.group(1)
                
                prompts.append(content)
    except Exception as e:
        pass

if prompts:
    # Obtener la última entrada registrada, limpiar saltos de línea y espacios en blanco
    last = prompts[-1].replace('\n', ' ').strip()
    # Truncar a 80 caracteres para que no rompa visualmente la barra de estado
    print(last[:80] + '...' if len(last) > 80 else last)
" 2>/dev/null)
fi

[[ -z "$LAST_PROMPT" ]] && LAST_PROMPT="—"

# ── Output final ───────────────────────────────────────────────────────────
printf "📁 %s | 🌿 %s | \033[94m\033[1m🧠 %s\033[0m (%s %s) | %s %s | 📊 %b %s%%\n └─💬 %s\n" \
  "$PROJECT_NAME" \
  "$GIT_BRANCH" \
  "$MODEL" \
  "$EFFORT" "$EFFORT_EMOJI" \
  "$STYLE_EMOJI" "$STYLE_LABEL" \
  "$BAR" \
  "$CTX_PCT" \
  "$LAST_PROMPT"