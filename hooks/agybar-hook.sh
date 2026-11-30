#!/bin/sh
# Touchbar Antigravity hook: records what each Antigravity conversation is doing.
# Usage (from ~/.gemini/config/hooks.json):
#   agybar-hook.sh SessionStart|PreInvocation|PreToolUse|PostToolUse|PostInvocation|Stop
# Writes ~/.gemini/agybar/sessions/<conversationId> as one line:
#   state since workStart updated pendingSince hintMs tool
# pendingSince is when the current tool call started (0 when none is running). Antigravity has no
# "waiting for approval" event, so the app treats a tool call that runs far longer than it should
# as waiting for you. hintMs is how long the tool itself says it will take (run_command's
# WaitMsBeforeAsync, command_status's WaitDurationSeconds).
#
# The hook only watches. PreToolUse prints nothing, so Antigravity's own permission rules decide
# every tool call; the other events print {} (no injected steps, never keeps the agent going).

event="$1"
reply() { [ "$event" = "PreToolUse" ] || printf '{}\n'; }

base="$HOME/.gemini/agybar"
dir="$base/sessions"
meta="$base/meta"
mkdir -p "$dir" "$meta" 2>/dev/null

input=$(cat)
field() { v=$(printf '%s' "$input" | plutil -extract "$1" raw -o - - 2>/dev/null) || v=""; printf '%s' "$v"; }

sid=$(field conversationId)
[ -z "$sid" ] && sid="${ANTIGRAVITY_CONVERSATION_ID:-default}"
sid=$(printf '%s' "$sid" | tr -cd 'A-Za-z0-9_-')
[ -z "$sid" ] && sid=default
f="$dir/$sid"
now=$(date +%s)

# Previous state of this conversation.
pstate=""; psince=$now; pwork=$now; ppend=0; phint=0; ptool=""
if [ -f "$f" ]; then
  read -r pstate psince pwork _up ppend phint ptool < "$f"
fi

state=working; tool=$ptool; pend=0; hint=0
case "$event" in
  SessionStart)
    # Antigravity starts a conversation when its first message is sent.
    [ -z "$(field lastUserInput)" ] && state=idle
    tool="" ;;
  PreInvocation)
    tool="" ;;                                   # the model is thinking
  PreToolUse)
    tool=$(field toolCall.name | tr -cd 'A-Za-z0-9_.-')
    pend=$now
    case "$tool" in
      run_command) hint=$(field toolCall.args.WaitMsBeforeAsync | tr -cd '0-9') ;;
      command_status) s=$(field toolCall.args.WaitDurationSeconds | tr -cd '0-9'); [ -n "$s" ] && hint=$((s * 1000)) ;;
    esac
    [ -z "$hint" ] && hint=0 ;;
  PostToolUse)
    t=$(field toolCall.name | tr -cd 'A-Za-z0-9_.-'); [ -n "$t" ] && tool=$t ;;
  PostInvocation)
    ;;
  Stop)
    case "$(field terminationReason)" in
      USER_CANCELED) state=idle ;;
      ERROR) state=failed ;;
      *) state=done ;;
    esac ;;
  *)
    reply; exit 0 ;;
esac

# Remember where the conversation's transcript lives (the app reads model and context from it) and
# which app is hosting it (so tapping the bar can bring it forward). Skipped on tool events, which
# fire most often, once it's known: hooks block the agent while they run.
if [ ! -f "$meta/$sid" ] || [ "$event" = "SessionStart" ] || [ "$event" = "PreInvocation" ] || [ "$event" = "Stop" ]; then
  transcript=$(field transcriptPath)
  cwd=$(field cwd); [ -z "$cwd" ] && cwd=$(field workspacePaths.0)
  model=$(field modelName | tr -cd 'A-Za-z0-9._-')
  # Lines 3-4: the app hosting this conversation, worked out once: the bundle id the app passed
  # down, and our ancestor pids (language_server -> Antigravity, or agy -> shell -> Terminal).
  app=""; chain=""
  if [ -f "$meta/$sid" ]; then
    app=$(sed -n 3p "$meta/$sid"); chain=$(sed -n 4p "$meta/$sid")
  fi
  if [ -z "$chain" ]; then
    app=$(printf '%s' "${__CFBundleIdentifier:-}" | tr -cd 'A-Za-z0-9._-')
    p=$PPID; i=0
    while [ -n "$p" ] && [ "$p" -gt 1 ] 2>/dev/null && [ $i -lt 15 ]; do
      chain="$chain $p"
      p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
      i=$((i + 1))
    done
    chain=${chain# }
  fi
  # Lines 5-6: project and git branch. Read here, inside Antigravity, which already has access to the
  # folder; the app reading it could bring up a macOS permission prompt.
  project=${cwd##*/}; branch=""
  if [ -n "$cwd" ]; then
    { read -r top; read -r common; read -r ref; } <<GIT
$(unset GIT_DIR GIT_WORK_TREE; git -C "$cwd" rev-parse --show-toplevel --git-common-dir --symbolic-full-name HEAD 2>/dev/null)
GIT
    case "$top" in /*) project=${top##*/} ;; esac
    case "$common" in /*/.git) common=${common%/.git}; project=${common##*/} ;; esac   # worktree: name the main repository
    case "$ref" in refs/heads/*) branch=${ref#refs/heads/} ;; esac                     # otherwise not on a branch
  fi
  printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n' "$transcript" "$cwd" "$app" "$chain" "$project" "$branch" "$model" > "$meta/$sid.tmp" \
    && mv -f "$meta/$sid.tmp" "$meta/$sid"
fi

# since: when this state began. workStart: when the current turn began (kept through tool calls).
since=$now; work=$now
busy() { [ "$1" = "working" ]; }
case "$state" in
  working)
    busy "$pstate" && { since=$psince; work=$pwork; } ;;
  done|failed)
    { busy "$pstate" || [ "$pstate" = "$state" ]; } && work=$pwork
    [ "$pstate" = "$state" ] && since=$psince ;;
esac

printf '%s %s %s %s %s %s %s\n' "$state" "$since" "$work" "$now" "$pend" "$hint" "$tool" > "$f.tmp" && mv -f "$f.tmp" "$f"
reply
exit 0
