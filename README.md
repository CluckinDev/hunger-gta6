# Hunger

**Your character gets hungry over time. Eat a meal, or recover more slowly.**

A single-player mod for GTA VI on PC.

<!-- Screenshots go here -->

> **Work in progress.** It is playable, but some things are not solved yet. See [Still to fix](#still-to-fix).

A light survival layer that uses the food, shops and eating gestures already in the game. Expect about one meal every hour and a half of play.

## Features

- A hunger bar sits under the game's own bars, only while the wheel is open.
- When you are hungry, health stops recovering and stamina comes back slowly. Hunger never kills you.
- Each character has their own hunger, kept between sessions.

## Requirements

- GTA VI **1.0.2.1**. Other versions are not supported.
- [VISE](https://github.com/letilav0/VISE). Developed with a lightly modified 0.9.5, and not tested yet with the standard version.
- Linux with **PengVIn**. For Windows, see below.

## Install

### Linux (PengVIn)

1. Download `hunger-2.1.0-pengvin.zip` from the **Releases** page.
2. Extract the `faim` folder into PengVIn's `mods` folder, usually `~/.local/share/PengVIn/mods`.
3. Turn on VISE and Hunger in PengVIn, then restart the game.

### Windows

**Experimental: not tested yet.** The mod is made of VISE scripts only, and VISE runs on Windows, so it should work.

1. Download `hunger-2.1.0-vise-scripts.zip` from the **Releases** page.
2. Extract it into the folder that already holds VISE's `scripts` folder, and let the folders merge.

If you try it, please open an issue to say how it went.

## Settings

Settings are at the top of the scripts. The names and comments in the code are in French.

- `faim/scripts/besoins.luau`: `DUREE_TOTALE` is the time to go from full to empty, `SEUIL_BAS` the level where the effects start.

## Still to fix

- The hunger bar can overlap the stamina bar while someone is grabbing you.

If you solve one of these, a pull request is very welcome.

## Build from source

`./build.sh` compiles the small native module with any C compiler and puts the archives in `dist/`.

## Make it yours

Fork it, take it apart, fix what bothers you, or use it as the starting point for your own mod. You do not need to ask. The licence only asks that you keep the credits and share your version's source under the same terms.

## Credits

- [No Hunger](https://github.com/viper-mods/mod-no-hunger) (GPL-3.0): how to find the current character's slot
- [Kerosene](https://github.com/ACDevkit/Kerosene) (MIT): food codes
- ViceNet: food codes
- PengVIn (GPL-3.0): `pengvin_mod.h`, the mod interface
- [VISE](https://github.com/letilav0/VISE) by letilav0 (MIT): the script engine this mod runs on

Vibe-coded with Claude, tested in the game by hand.

## Licence

[GPL-3.0-or-later](LICENSE). Third-party notices are in [`licenses`](licenses).

This is an unofficial fan project, not affiliated with Rockstar Games or Take-Two Interactive. It contains no game files.
