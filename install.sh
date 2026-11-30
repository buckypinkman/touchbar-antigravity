#!/bin/sh
# Builds Touchbar Antigravity, installs the Antigravity hooks, and (optionally) starts it at login.
#   ./install.sh            build + hooks + launch
#   ./install.sh --login    also start Touchbar Antigravity automatically when you log in
#   ./install.sh --uninstall
set -e
cd "$(dirname "$0")"
DATA_DIR="$HOME/.gemini/agybar"
HOOKS="$HOME/.gemini/config/hooks.json"
AGENT="$HOME/Library/LaunchAgents/com.touchbarantigravity.app.plist"

if [ "$1" = "--uninstall" ]; then
  if [ -f "$HOOKS" ]; then
    python3 - "$HOOKS" <<'PY'
import json, os, sys
p = sys.argv[1]
h = json.load(open(p))
h.pop("touchbar-antigravity", None)
if h:
    json.dump(h, open(p, "w"), indent=2)
else:
    os.remove(p)   # it only held our hooks
PY
  fi
  launchctl unload "$AGENT" 2>/dev/null || true
  rm -f "$AGENT"; pkill -x TouchbarAntigravity || true
  rm -rf "$DATA_DIR"
  echo "Touchbar Antigravity removed."
  exit 0
fi

./build.sh
mkdir -p "$DATA_DIR" "$HOME/.gemini/config"
cp hooks/agybar-hook.sh "$DATA_DIR/agybar-hook.sh"
chmod +x "$DATA_DIR/agybar-hook.sh"

# Antigravity reads global hooks from ~/.gemini/config/hooks.json (the app, agy and the IDE alike).
# Each top-level key there is one named hook, so ours lives under "touchbar-antigravity" and
# everything else in the file is left as it is.
[ -f "$HOOKS" ] && cp "$HOOKS" "$HOOKS.agybar-backup"
python3 - "$HOOKS" <<'PY'
import json, os, sys
p = sys.argv[1]
h = json.load(open(p)) if os.path.exists(p) and os.path.getsize(p) > 0 else {}
cmd = lambda ev: {"type": "command", "command": '"$HOME/.gemini/agybar/agybar-hook.sh" ' + ev, "timeout": 5}
flat = lambda ev: [cmd(ev)]
grouped = lambda ev: [{"matcher": "*", "hooks": [cmd(ev)]}]
h["touchbar-antigravity"] = {
    "SessionStart": flat("SessionStart"),
    "PreInvocation": flat("PreInvocation"),
    "PreToolUse": grouped("PreToolUse"),
    "PostToolUse": grouped("PostToolUse"),
    "PostInvocation": flat("PostInvocation"),
    "Stop": flat("Stop"),
}
json.dump(h, open(p, "w"), indent=2)
print("Hooks installed in", p)
PY

if [ "$1" = "--login" ]; then
  mkdir -p "$HOME/Library/LaunchAgents"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.touchbarantigravity.app</string>
  <key>ProgramArguments</key><array><string>$(pwd)/build/Touchbar Antigravity.app/Contents/MacOS/TouchbarAntigravity</string></array>
  <key>RunAtLoad</key><true/>
</dict></plist>
PLIST
  launchctl unload "$AGENT" 2>/dev/null || true
  launchctl load "$AGENT"
  echo "Touchbar Antigravity will start at login."
fi

if pgrep -x TouchbarClaude >/dev/null 2>&1; then
  echo "Note: Touchbar Claude is running too. Only one of them can own the Touch Bar at a time."
fi
pkill -x TouchbarAntigravity 2>/dev/null || true
sleep 0.5
open "build/Touchbar Antigravity.app"
echo "Touchbar Antigravity is running. Look at your Touch Bar."
echo "Antigravity picks up the hooks right away: send a message to see it work."
