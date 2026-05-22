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

## Setup

### 1. Clone and build

```bash
git clone https://github.com/your-username/claudeview.git
cd claudeview
make install
```

`make install` builds the app, signs it ad-hoc, and registers it as a Launch Agent so it starts automatically on login.

### 2. Enable subscription data (optional but recommended)

Active session data (context %) is available immediately. Subscription quota data (5-hour / 7-day limits) requires a Claude Code **statusline hook** that writes to `~/.claude/claudeview_cache.json`.

#### 2a. Create the hook script

```bash
mkdir -p ~/.claude/hooks
cat > ~/.claude/hooks/claudeview_statusline.py << 'EOF'
#!/usr/bin/env python3
import sys, json, time, pathlib

data = json.load(sys.stdin)
data["updatedAt"] = time.time()
cache = pathlib.Path.home() / ".claude" / "claudeview_cache.json"
cache.write_text(json.dumps(data))
EOF
chmod +x ~/.claude/hooks/claudeview_statusline.py
```

#### 2b. Register the hook in Claude Code settings

Add the following to `~/.claude/settings.json` (create it if it doesn't exist):

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "python3 ~/.claude/hooks/claudeview_statusline.py"
          }
        ]
      }
    ]
  }
}
```

After the next Claude Code response the subscription panel will populate automatically.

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
