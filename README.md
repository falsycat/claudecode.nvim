# claudecode.nvim

A Neovim plugin that integrates the [Claude Code](https://claude.ai/code) CLI as a managed multi-session experience. Launch and control multiple Claude Code sessions from a persistent sidebar.

## Requirements

- Neovim >= 0.9.0
- [Claude Code CLI](https://claude.ai/code) — `claude` must be available in your `PATH`

## Installation

### lazy.nvim

```lua
{
  "falsycat/claudecode.nvim",
  config = true,
}
```

With custom options:

```lua
{
  "falsycat/claudecode.nvim",
  opts = {
    sidebar = {
      width    = 40,
      position = "right",  -- "left" | "right"
    },
    float = {
      width  = 0.85,  -- fraction of &columns
      height = 0.85,  -- fraction of &lines
    },
    -- String form uses the shell; table form uses exec directly.
    claude_cmd        = "claude",
    -- claude_cmd     = { "claude", "--model", "claude-opus-4-5" },
    blink_interval_ms = 200,  -- blink toggle interval on unread notification (ms)
    blink_count       = 6,    -- number of blink toggles
  },
}
```

## Usage

### Command

| Command | Description |
|---------|-------------|
| `:ClaudeCodeToggle` | Open / close the sidebar |

### Sidebar keymaps

| Key | Action |
|-----|--------|
| `a` | Start a new Claude Code session |
| `r` | Resume the last conversation (`claude --resume`) |
| `q` / `d` | Stop the session under the cursor |
| `<CR>` / `o` | Focus the session window if open, otherwise open a float |
| `<C-v>` | Focus the session window if open, otherwise open a vertical split |
| `1` – `9` | Jump the cursor to the Nth session |

### Sidebar layout

```
 Claude Code Sessions
 ──────────────────────────────────────
 ● #1  [unread]
   Editing src/main.lua
   just now
 ──────────────────────────────────────
 · #2  [read]
   (new session)
   2m ago
 ──────────────────────────────────────

 a new  r resume  d/q stop
 CR/o float  ^v vsplit
 1-9 jump to session #n
```

### Session status

| Icon | State | Meaning |
|------|-------|---------|
| `●` | `unread` | Output arrived while the session was not visible |
| `·` | `read` | No unseen output |

When a session receives output while not visible, its sidebar rows blink and the session is marked **unread**. The state clears automatically the next time the session buffer is entered.

The session title updates in real time from the terminal's OSC title sequence (set by Claude Code as it works).

### Terminal keymaps

These keymaps are set automatically on each session buffer.

| Context | Key | Action |
|---------|-----|--------|
| Float (terminal mode) | `<C-c>` | Exit terminal mode → Normal mode |
| Float (terminal mode) | `<Esc>` | Pass Esc to the Claude process |
| Float (normal mode) | `<Esc>` / `q` | Close the window (session keeps running) |
| Vertical split (terminal mode) | `<C-c>` | Exit terminal mode → Normal mode |
| Vertical split (terminal mode) | `<Esc>` | Pass Esc to the Claude process |

To forcefully terminate a session, return to the sidebar and press `q` or `d`.

## Session lifecycle

- Sessions are **persistent**. Closing a float or split window does not kill the underlying process.
- Pressing `q` or `d` in the sidebar stops the process and removes the session from the list.
- If a session is already open in a window, `<CR>` / `o` / `<C-v>` will focus that window rather than opening a duplicate.

## Highlight groups

All groups are defined with `default = true`, so your colorscheme can override them.

| Group | Default | Used for |
|-------|---------|----------|
| `ClaudeCodeUnread` | Yellow, bold | Session with unseen output |
| `ClaudeCodeRead`   | links to `Comment` | Session with no unseen output |
| `ClaudeCodeBlink`  | Background highlight | Blink effect on unread notification |
| `ClaudeCodeHeader` | links to `Title` | Sidebar header |
| `ClaudeCodeSep`    | links to `NonText` | Separator lines |

Example override:

```lua
vim.api.nvim_set_hl(0, "ClaudeCodeUnread", { fg = "#ff9e64", bold = true })
```

## License

WTFPLv2
