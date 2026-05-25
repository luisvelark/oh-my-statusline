#!/bin/bash

# Leer JSON desde stdin (Claude Code lo envía por stdin)
input=$(cat)

# Extraer campos con jq
MODEL=$(jq -r '.model.display_name // .model.id // "?"' <<< "$input")
PROJECT=$(jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // "?"' <<< "$input")
EFFORT=$(jq -r '.effort.level // "?"' <<< "$input")
STYLE=$(jq -r '.output_style.name // "?"' <<< "$input")

# Nombre corto del proyecto (último componente del path)
PROJECT_NAME="${PROJECT##*/}"

# Colores ANSI — usar printf con \033 directamente (no echo, no \033 en variables)
# Esto funciona igual en bash 4 y 5, con o sin -e

if [[ "$1" == "--debug" ]]; then
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
  # Path del log relativo al directorio del script, no al CWD
  SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
  echo "$TIMESTAMP: $input" >> "$SCRIPT_DIR/statusline.log"
fi

# Output siempre (debug o no) — printf interpreta \033 de forma nativa
printf "\033[44m\033[37m🔵 %s\033[0m | 🗂 %s | ⚡ %s | 🎨 %s\n" \
  "$MODEL" "$PROJECT_NAME" "$EFFORT" "$STYLE"