# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

New project with basic structure initialized. Contains custom status line configuration for Claude Code.

## Local Configuration

### Permissions

Local permissions are configured in `.claude/settings.local.json`:

- `Bash(chmod +x *)` — allows executing chmod to make files executable

### Status Line

A custom status line is configured in `.claude/settings.json`. It displays:

- **Model** — the currently active Claude model
- **Project** — the project directory name
- **Effort** — the current effort level
- **Style** — the output style in use

The status line is rendered by `.claude/statusline.sh`:

- Reads JSON from Claude Code's stdin
- Extracts model, project, effort, and style fields via `jq` or Python
- Handles backup logs from the previous session if stdin is empty
- Extracts short project names
- Fetches Git branches
- Calculates context percentage for the token bar
- Determines the last prompt from the chat transcript to display in the status line
- Outputs an ANSI-colored status bar (`🔵 model | 🌿 branch | 🧠 model (effort emoji) | emoji style | 📊 bar%`)
- When run with `--debug`, logs each event with timestamp to `.claude/statusline.log`

### Scripts

| Script                  | Purpose                                            |
| ----------------------- | -------------------------------------------------- |
| `.claude/statusline.sh` | Renders the custom status line in Claude Code's UI |

## Commands

_(Add build/test/lint commands here once project manifest files exist)_
