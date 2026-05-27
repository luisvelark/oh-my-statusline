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

- **Project** — the project directory name (`📁 {Project Name}`)
- **Git Branch** — the current Git branch (`🌿 {Git Branch}`)
- **Model and Effort** — the active Claude model and its effort level (`🧠 {Model} ({Effort} {Effort Emoji})`)
- **Output Style** — the current output style (`{Style Emoji} {Style Label}`)
- **Context** — token window usage percentage and progress bar, with color coding (`📊 Contexto ... {Percentage}%`)
- **Cost** — estimated USD cost (`💰 ${Cost}`)
- **Last Prompt** — the most recent user prompt (`└─💬 {Last Prompt}`)

The status line is rendered by `.claude/statusline.sh`:

- Reads JSON from Claude Code's stdin
- Extracts model, project, effort, and style fields via `jq`
- Handles backup logs from the previous session if stdin is empty
- Extracts short project names
- Fetches Git branches
- Calculates context percentage for the token bar
- Determines the last prompt from the chat transcript to display in the status line
- The status line displays information categorized above, separated by pipes (`|`). It includes emojis and labels for clarity, with the last prompt appearing on a new line.
- When run with `--debug`, logs each event with timestamp to `.claude/statusline.log`

### Scripts

| Script                  | Purpose                                            |
| ----------------------- | -------------------------------------------------- |
| `.claude/statusline.sh` | Renders the custom status line in Claude Code's UI |

## Commands

_(Add build/test/lint commands here once project manifest files exist)_
