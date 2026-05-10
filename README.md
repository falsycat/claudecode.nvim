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
    claude_cmd        = "claude",
    status_refresh_ms = 800,  -- polling interval for status detection (ms)
    blink_interval_ms = 200,  -- blink toggle interval on status change (ms)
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
| `b` | Branch the session under the cursor (creates a new independent session) |
| `q` | Stop the session under the cursor |
| `<CR>` / `o` | Open the session in a floating window |
| `<C-v>` | Open the session in a vertical split |
| `1` – `9` | Jump the cursor to the Nth session |

### Sidebar layout

```
 Claude Code Sessions
 ──────────────────────────────────────
 ⠋ #1  [thinking]
   (new session)
   5s ago
 ──────────────────────────────────────
 ❯ #2  [awaiting]
   (branched from #1)
   2m ago
 ──────────────────────────────────────
 · #3  [idle]
   12m ago
 ──────────────────────────────────────
```

### Session status

| Icon | Status | Meaning |
|------|--------|---------|
| `⠋` | `thinking` | Claude is actively processing (spinner visible) |
| `❯` | `awaiting` | Claude is asking for a choice or tool/edit permission |
| `·` | `idle` | Normal input prompt — waiting for your message |

When a session's status changes, the corresponding sidebar rows blink to notify you.

State machine: `idle → thinking → awaiting → idle`

### Terminal keymaps

These keymaps are set automatically on each session buffer.

| Context | Key | Action |
|---------|-----|--------|
| Float window | `<C-c>` / `<Esc>` | Close the window (session keeps running) |
| Vertical split | `<C-c>` / `<Esc>` | Exit terminal mode → Normal mode (session keeps running) |

To forcefully terminate a session, return to the sidebar and press `q`.

## Session lifecycle

- Sessions are **persistent**. Closing a float or split window does not kill the underlying process.
- Pressing `q` in the sidebar stops the process and removes the session from the list.
- `b` (branch) creates a new independent session tagged with `(branched from #N)` for reference. True checkpoint branching is not supported by the Claude Code CLI.

## Highlight groups

All groups are defined with `default = true`, so your colorscheme can override them.

| Group | Default | Used for |
|-------|---------|----------|
| `ClaudeCodeThinking` | Yellow, bold | `thinking` status |
| `ClaudeCodeAwaiting` | Green | `awaiting` status |
| `ClaudeCodeIdle` | links to `Comment` | `idle` status |
| `ClaudeCodeBlink` | Background highlight | Blink effect on status change |
| `ClaudeCodeHeader` | links to `Title` | Sidebar header |
| `ClaudeCodeSep` | links to `NonText` | Separator lines |

Example override:

```lua
vim.api.nvim_set_hl(0, "ClaudeCodeThinking", { fg = "#ff9e64", bold = true })
```

## License

MIT
