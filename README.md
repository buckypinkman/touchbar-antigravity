# Touchbar Antigravity

The Antigravity logo comes to life on your MacBook Touch Bar and shows what your [Google Antigravity](https://antigravity.google) agent is doing!

<img width="550" alt="Touchbar Antigravity on a real Touch Bar, building" src="docs/building.png" />

It's a remake of [Touchbar Claude](https://github.com/nokzon/touchbar-claude) by Janelle Tan, rewired for Antigravity's lifecycle hooks. It's tested with the Antigravity app and the `agy` CLI. The Antigravity IDE reads the same hooks file, so it should work there too.

The character is the Antigravity logo, traced from the app's own icon and drawn as a vector every frame, so it can squash, stretch, bend its legs and flip.

<br>

## What it shows (╭ರ_•́)

Each animation below is rendered by the app's own drawing code. The still under it is a screenshot from a real Touch Bar.

#### Ready: hovering

No conversation is working. It floats over a little light pad while motes drift *upwards* under it. Every so often it glides across and turns a slow somersault in mid-air.

<img width="500" alt="Ready animation" src="docs/ready.gif" />
<br>
<img width="550" alt="Ready on a real Touch Bar" src="docs/ready.png" />

#### Building: liftoff

The agent is thinking or using a tool. A flame roars out from under the arch, exhaust in the four Google colours splashes on the ground, stars streak past and the colour cap swirls. The title cycles through verbs like *Levitating…* and *Orbiting…*, and the subtitle says what the agent is doing and for how long.

<img width="500" alt="Building animation" src="docs/building.gif" />
<br>
<img width="550" alt="Building on a real Touch Bar" src="docs/building.png" />

#### Needs you: tapping a foot

The agent asked you a question, or a tool is waiting for your approval. Gravity is back on: it stands on the ground tapping a foot (tap, tap, tap… pause) and pings for attention, with a bouncing "?".

<img width="500" alt="Needs you animation" src="docs/needs-you.gif" />
<br>
<img width="550" alt="Needs you on a real Touch Bar" src="docs/needs-you.png" />

#### Done: backflip and fireworks

A turn finished. It crouches, launches into a backflip, lands with a wobble, hops twice while fireworks go off, then floats proudly for a minute with a glow and twinkling sparkles.

<img width="500" alt="Done animation" src="docs/done.gif" />
<br>
<img width="550" alt="Done on a real Touch Bar" src="docs/done.png" />

#### Stopped: gravity wins

A turn ended with an error. It topples over, the colour drains out and it sees stars. Every few seconds it tries to get up, sputters, and flops back down.

<img width="500" alt="Stopped animation" src="docs/stopped.gif" />
<br>
<img width="550" alt="Stopped on a real Touch Bar" src="docs/stopped.png" />

The small logo in the Control Strip plays the same animations, so you can see what the agent is doing even when the full bar is hidden.

### How it knows the agent needs you

Antigravity has no hook for "waiting for your approval", so Touchbar Antigravity works it out:

- When the agent uses `ask_question`, it shows **Needs you** straight away.
- When a tool runs much longer than it should, it's waiting on you. A command counts as waiting once it has run 5 seconds past its own `WaitMsBeforeAsync`, because by then Antigravity would have moved it to the background. A file read or edit counts after 6 seconds, and a search after 15.
- Tools that can legitimately take a long time (subagents, the browser, MCP tools, web search) never count as waiting.

<br>

## Tap and hold (｡- .•)

- **Tap** the logo to jump back to the Antigravity window (or the terminal running `agy`).
- **Hold** the logo to see details about the conversation:

<img width="520" alt="Details for a conversation" src="docs/details.png" />

| Detail | Antigravity app | `agy` CLI |
|---|:---:|:---:|
| Model and effort | ✓ | ✓ |
| Context used | ✓ | ✓ |
| Time since the last reply | ✓ | ✓ |
| Project and branch | ✓ | ✓ |

The model and context come from the conversation's transcript, which Antigravity writes after each reply. Antigravity doesn't share plan quotas or the context limit with hooks, so those aren't shown.

<br>

## Install („• ֊ •„)

Open Terminal and go to the project folder:

```bash
cd path/to/touchbar-antigravity
```

Run the installer. It builds the app, sets up the Antigravity hooks and starts it:

```bash
./install.sh
```

To have it start on its own every time you log in, run this once instead:

```bash
./install.sh --login
```

### What the installer changes

- Adds one named hook, `touchbar-antigravity`, to `~/.gemini/config/hooks.json`. Anything else in that file stays as it is, and a backup is saved next to it as `hooks.json.agybar-backup`.
- Copies the hook script to `~/.gemini/agybar/`, where it also keeps each conversation's status.

The hook only watches. It never makes a permission decision: for `PreToolUse` it prints nothing, so your own Antigravity permission settings decide every tool call. Each hook takes about 25 ms.

### Already using Touchbar Claude?

Both apps want the Touch Bar, so run one at a time. Quit Touchbar Claude from its menu bar icon before you start this one, or the two will keep taking the bar from each other.

<br>

## Everyday use (๑'ᵕ'๑)⸝*

You only need to install once. After that:

- **Start it** (for example after restarting your Mac): `open "build/Touchbar Antigravity.app"`
- **After changing the code:** `./build.sh`, then quit Touchbar Antigravity from its menu bar icon and open it again
- **Preview an animation:** menu bar icon → Preview animation (Ready, Building, Needs you, Done + fireworks, Stopped)
- **Hide it for a while:** menu bar icon → Hide from Touch Bar. It comes back the next time the agent's status changes.
- **Taking a screenshot:** while the macOS screenshot tools are open (⌘⇧3, ⌘⇧4, ⌘⇧5, ⌘⇧6), the bar steps aside so the Touch Bar can show their controls, then comes back.
- **Stop it:** menu bar icon → Quit Touchbar Antigravity

<br>

## How it works (ᵔ◡ᵔ)

1. Antigravity runs [`hooks/agybar-hook.sh`](hooks/agybar-hook.sh) at each step of a conversation (start, before and after each model call and tool call, and when it stops). The hook writes one line per conversation to `~/.gemini/agybar/sessions/`: its state, when the turn started and which tool is running.
2. The app ([`Sources/main.swift`](Sources/main.swift)) reads those files a few times a second, works out the overall state and owns the Touch Bar and the menu bar icon.
3. [`Sources/Logo.swift`](Sources/Logo.swift) is the character: the traced outline, its colours and every animation, drawn fresh each frame.
4. [`Sources/Details.swift`](Sources/Details.swift) reads the model and context for the hold-to-see details from the conversation's transcript.

<br>

## Uninstall (•́ ᴖ •̀)

```bash
./install.sh --uninstall
```

This removes the `touchbar-antigravity` hook from `~/.gemini/config/hooks.json` (and deletes the file if nothing else is in it), the login item and `~/.gemini/agybar/`.

<br>

## License

Based on [Touchbar Claude](https://github.com/nokzon/touchbar-claude), made by [Janelle Tan](https://github.com/nokzon). Released under the [MIT License](LICENSE).

If you share or build on this, please keep the copyright notice and link back to the original.
