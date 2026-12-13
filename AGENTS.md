# Reaction Trainer

A visual reaction-speed training game for Rokid Glasses (monochrome-green interface).

## What it does

Targets fly from the top or bottom edge toward a central strike zone in the middle of a 480x352 canvas. Each target carries a direction marker: an up arrow (up) or a down arrow (down). The player presses the matching direction key at the moment the target enters the strike zone.

## How to play

- ArrowUp: strike an up-direction target while it is inside the strike zone.
- ArrowDown: strike a down-direction target while it is inside the strike zone.
- Enter: start / restart the game.
- Backspace: back / exit (handled by the runtime).

## Scoring

- PERFECT (correct direction, within about 40px of zone center): score += 100 x comboMultiplier, combo + 1.
- GOOD (correct direction, about 40-80px from center): score += 100, combo resets to 0.
- WRONG (wrong direction while a target is in the window): lose 1 life, combo resets.
- MISS (target passes the strike zone): lose 1 life, combo resets.
- 3 lives total. The game ends when all lives are lost.
- Difficulty scales with elapsed time and combo: targets get faster and spawn intervals shorten. Level rises every 15 seconds.

## Technical

- Single-file Page: `pages/game/game.ink` (Canvas rendering + DOM HUD overlay + all game logic).
- Canvas rendering via `wx.createCanvasContext` and a `requestAnimationFrame` loop; HUD and overlays are rendered in the template.
- Hit feedback has multiple layers: expanding ripple, particle sparks, floating verdict text, and short speech-synthesis cues.
- Monochrome-green visual language rooted in `#40ff5e` over a transparent black floor.
- No special permissions required (camera, microphone, and location are not used).
