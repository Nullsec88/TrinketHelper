![Trinket Helper](docs/page/hero.png)

# Trinket Helper

A trinket manager for **World of Warcraft: Forever**. Put your trinkets in order once. It keeps your best two on, brings in the next when one is used, and wears a riding pair while you're mounted. Get off, and you're back to what you had.

![Ranked keeps your best two on](docs/page/ranked.gif)

![Mount up and your riding pair goes on; get off and Ranked takes over again](docs/page/mount.gif)

![Making a riding profile](docs/page/profile.gif)

![Lining up two trinkets in a fight](docs/page/swap.gif)

![The originals and one for each class](docs/page/themes.png)

**Twenty living themes.** They move all the time, and the whole panel joins in when you swap or use a trinket.

![Twenty living themes](docs/page/living.jpg)

## Install

**The easy way, with automatic updates:** in [WowUp](https://wowup.io), choose *Install from URL* and paste `https://github.com/Nullsec88/TrinketHelper`.

**By hand:**

1. Download `TrinketHelper-x.y.z.zip` from the [latest release](https://github.com/Nullsec88/TrinketHelper/releases/latest).
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns`. You should end up with a folder called `TrinketHelper` there.
3. Start the game. If it was already running, exit it fully first.

## Update

- **CurseForge or WowUp** updates it for you, like your other add-ons.
- **On Windows without either:** close the game, open `Interface\AddOns\TrinketHelper` and double-click **Update Trinket Helper.cmd**. It downloads the newest release from this page, checks it, and installs it. (The CurseForge download leaves this file out.)
- **In the game:** when someone in your guild or group has a newer version, chat tells you, once each time you log in, and a dot appears on the gear. Click the message, or **Get updates** in the settings, for the steps.

Your settings, rankings and profiles are kept every time. After an update, a window shows what's new since the version you had. You can read it again from the settings, or see [every version here](CHANGELOG.md).

## What it does

![The demo: make a profile, wear it when you mount, then Ranked](docs/demo.png)

- **Swap:** click a trinket for the top slot, Shift-click for the bottom slot. In a fight it lines up and waits, because the game doesn't allow swaps in combat.
- **Ranked:** put your trinkets in order, best first. When you use one, the next ready one goes on, and the best comes back when it's ready again.
- **Lock and keep on:** lock a trinket in its slot whatever the ranking says, and set how long each one stays on after you use it.
- **Profiles:** six named pairs, such as Opener, Fight or Raid. One click puts both on. They can also go on when you stealth or when a fight ends.
- **Auto ranking:** switch it on in the ranked list and it wears your most damaging trinkets for the dungeon or raid you're in, or for the enemy you pick. It reads what each trinket does, knows who lives there, and learns who is immune as you fight. The damage numbers are estimates. Your own order is saved.
- **Trinket tips:** when your trinket is wasted on what you're fighting, a small card suggests a better one. It never swaps without your click.
- **When I mount:** choose a profile for riding. It goes on when you mount, and what you had before comes back when you get off. If Ranked was on, it takes over again.
- **Keys:** give any trinket or profile a key.
- **Themes:** one for each class and three for anyone. Each character keeps its own.
- **Small when you want it:** the arrow under *Set order* folds the panel down to the two trinkets you're wearing.

Everything is on buttons with help when you hover. New to it? Click the **?** on the panel for a demo of about a minute. Nothing you own is used or swapped.

*The pictures here use placeholder icons. In the game you see your own trinkets.*

## Found a problem?

[Open an issue](https://github.com/Nullsec88/TrinketHelper/issues) and say what you were doing, which theme you use, and add a screenshot if you can.

## For developers

To release a new version:

1. Change `## Version` in `TrinketHelper/TrinketHelper.toc`.
2. Add an entry at the top of `CHANGELOG.md`, under **New**, **Changed** and **Fixed**.
3. Run `python3 tools/build.py`. It checks the entry and puts it in the add-on for the *What's new* window.
4. Push to `main`. GitHub runs the tests, builds the downloads, publishes the release, and sends it to CurseForge (that needs the repository secret `CF_API_KEY`).

Versions are `major.minor.patch`: the last number goes up for fixes, the middle one for new things, and the first one when something players rely on changes.

The tests run the add-on in a small imitation of the game:

```
pip install lupa pillow
python3 tests/run.py   # behaviour, in every theme (ONLY=priest,rogue for some)
python3 tests/fit.py   # does every word fit, in every theme and size
```

## Credits

The fonts in `TrinketHelper/art` are open source under the SIL Open Font License. Each one's licence is next to it.

Trinket Helper is a fan-made add-on and isn't affiliated with Blizzard Entertainment.

What lives in the Classic dungeons comes from [CMaNGOS Classic-DB](https://github.com/cmangos/classic-db); the newer dungeons come from player guides. See [docs/dungeons.md](docs/dungeons.md).
