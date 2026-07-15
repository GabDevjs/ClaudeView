# ClaudeView

A macOS menu bar app that monitors your [Claude Code](https://claude.ai/code) usage in real time — subscription limits, active sessions, context window usage, and token statistics.

## Features

- **Subscription usage** — 5-hour and 7-day quota bars with reset countdown
- **Active sessions** — lists every running Claude Code process with context window fill %
- **Token stats** — messages, tool calls, and tokens by model over a configurable window (default: last 7 days)
- **Menu bar icon** — turns orange at 80 % and red at 95 % usage

## Requirements

- macOS 13 Ventura or later
- Xcode Command Line Tools (`xcode-select --install`)
- Python 3 (already present on macOS and virtually every Linux distro) — used by the local/remote status collector, no extra packages needed

## Setup

### 1. Clone and build

```bash
git clone https://github.com/your-username/claudeview.git
cd claudeview
make install
```

`make install` builds the app, signs it ad-hoc, and registers it as a Launch Agent so it starts automatically on login.

### 2. Enable subscription data (required for quota bars)

Active session / context data is gathered directly by the bundled collector script. Subscription quota data (5-hour / 7-day limits) requires a Claude Code **statusLine hook** that writes to `~/.claude/claudeview_cache.json` — this must be the `statusLine` hook type, not `PostToolUse`; only the statusLine payload carries `rate_limits`/`context_window`/`model` data.

#### 2a. Create the hook script

```bash
mkdir -p ~/.claude/hooks
cat > ~/.claude/hooks/claudeview_statusline.py << 'EOF'
#!/usr/bin/env python3
import json, sys, time, os

try:
    data = json.load(sys.stdin)
except Exception:
    data = {}

rl = data.get('rate_limits', {})
five_h = rl.get('five_hour', {})
seven_d = rl.get('seven_day', {})
ctx = data.get('context_window', {})
model = data.get('model', {})

cache = {
    'model': model.get('id', ''),
    'modelDisplay': model.get('display_name', ''),
    'fiveHourPct': five_h.get('used_percentage'),
    'fiveHourResetsAt': five_h.get('resets_at'),
    'sevenDayPct': seven_d.get('used_percentage'),
    'sevenDayResetsAt': seven_d.get('resets_at'),
    'contextWindowPct': ctx.get('used_percentage'),
    'updatedAt': time.time(),
}
with open(os.path.expanduser('~/.claude/claudeview_cache.json'), 'w') as f:
    json.dump(cache, f)

parts = []
if five_h.get('used_percentage') is not None: parts.append(f"5h: {five_h['used_percentage']:.1f}%")
if seven_d.get('used_percentage') is not None: parts.append(f"7d: {seven_d['used_percentage']:.1f}%")
if ctx.get('used_percentage') is not None: parts.append(f"ctx: {ctx['used_percentage']:.1f}%")
print(' | '.join(parts) if parts else 'ClaudeView ativo')
EOF
chmod +x ~/.claude/hooks/claudeview_statusline.py
```

#### 2b. Register the hook in Claude Code settings

Add the following to `~/.claude/settings.json` (create it if it doesn't exist). Note the key is `statusLine`, **not** a `hooks.PostToolUse` entry — the latter never receives quota data and is a common misconfiguration:

```json
{
  "statusLine": {
    "type": "command",
    "command": "python3 ~/.claude/hooks/claudeview_statusline.py"
  }
}
```

The cache updates on Claude Code's normal statusline refresh — no need to wait for a full response.

### 3. Track Claude Code usage on a remote machine (e.g. a dev VM/server)

If you also run Claude Code over SSH on another machine, repeat step 2 on that machine, then add its `~/.ssh/config` host alias to ClaudeView's Preferences → "Máquinas remotas (via SSH)". ClaudeView polls it over `ssh <alias>` (must be key-based / passwordless — `ssh <alias>` from a terminal with no prompt) on the same refresh interval as local, so usage from that machine shows up in the menu bar too, even though Claude Code isn't running on this Mac.

## Makefile reference

| Command | Description |
|---|---|
| `make build` | Compile release binary |
| `make run` | Run directly (without app bundle) |
| `make app` | Build `.app` bundle with ad-hoc signature |
| `make dmg` | Package into a distributable `.dmg` |
| `make install` | Build, bundle, and register as Launch Agent |
| `make uninstall` | Stop and remove the Launch Agent |
| `make restart` | Reload the Launch Agent |

## Configuration

Open the app from the menu bar → gear icon → Preferences:

| Setting | Default | Description |
|---|---|---|
| Show percentage | On | Display usage % next to the menu bar icon |
| Alert threshold | 80 % | Color changes to orange above this value |
| History window | 7 days | Range for token and session statistics |
| Refresh interval | 60 s | How often historical stats are recalculated |

## Uninstall

```bash
make uninstall
rm -rf ClaudeView.app
```

## License

MIT
