# STAR RAID (星际突击)

A vertical space shooter (shoot'em-up) for Rokid Glasses, rendered in the monochrome-green visual language.

## What it does

The player pilot is on the left of a 480x352 canvas and auto-fires to the right. Destroy incoming enemies, dodge enemy fire, collect power-ups, and survive escalating waves with periodic bosses.

## How to play

- ArrowUp (swipe forward): move the ship up one step.
- ArrowDown (swipe back): move the ship down one step.
- Enter: start / restart. During play, Enter triggers a smart bomb (clears enemy bullets and damages all enemies).
- Backspace (double-tap): back / exit (handled by the runtime).

Shots travel horizontally from the ship's current height, so line the ship up with an enemy's height to hit it, and move away to dodge.

## Scoring & systems

- Enemies: grunt (10), zigzag (15), shooter (20), heavy (50); boss (300 + wave x 40).
- Weapon power-up raises shot spread (up to level 4); bomb power-up adds a bomb; life power-up restores a life.
- 3 lives. Colliding with an enemy or enemy bullet costs a life and drops the weapon to level 1 (brief invulnerability after a hit).
- Difficulty scales over time; a boss appears every 5 waves.

## Technical

- Single-file Page: `pages/game/game.ink` (Canvas rendering + DOM HUD overlay + all game logic).
- Canvas via `wx.createCanvasContext` + `requestAnimationFrame` loop; HUD and overlays in the template.
- Neon monochrome-green style: parallax starfield, glow, particle explosions, shockwave rings, screen shake.
- No special permissions required.
