# Galt Valley

Rebuild the economy of a rural valley. You begin with a farm that owes back taxes and end by asking the town for a charter, with a fishery, a forest, a mine and a resort to manage along the way.

**Play it:** https://financeprofessormckee.github.io/Galt-Valley/

The campaign has five chapters and 54 seasons. It runs in a browser on a computer. The screens are too wide for a phone. The first visit downloads about 67 MB.

This is a **beta**. The campaign is complete, but it needs players. [Tell me what you think](https://github.com/financeprofessormckee/Galt-Valley/issues), above all where you were bored, confused or stuck.

## How to play

1. Each season has four weeks, and each week three actions. Work the farm, fish, cut timber or visit someone.
2. When the actions are spent, the button at the top left moves the season along.
3. Later you appoint committees and divide the town's surplus at the Council. What you decide takes effect the following season.
4. Open the **Chapter** tab to see what the current chapter asks for and how long you have.

Fish and timber grow back slowly. Taking more than they can replace pays well for a while.

Fish, timber, ore and produce change price each season. The line above the calendar shows what they fetch now, and the price holds until the season ends.

## Your save

Choose **Save** at the start of a season, before your first action. There is one save, and saving again replaces it. Your browser holds the save, so clearing its site data erases it. It keeps a log of your progress there too, which is never sent anywhere.

## Known problems

- The figures cover much of the picture behind them. A new layout is planned.
- The dialogue is still being revised.
- The screens are plain, and some labels are terse.
- The music and pictures make the first download about 67 MB.

## Privacy

The game has no accounts, ads or analytics, and it sends nothing from your browser. GitHub hosts the page and receives the usual visitor information, such as your IP address.

## How it was made

The code was written with AI coding agents in [Godot](https://godotengine.org) 4.6. The pictures were made for the game with OpenAI's image generator. The music was composed for the game and recorded in MuseScore Studio with Muse Sounds. A few symbols come from a subset of [DejaVu Sans](fonts/LICENSE-DejaVu.txt).

## Run it from the source

1. Install [Godot 4.6.2](https://godotengine.org/download/archive/4.6.2-stable/), the standard version.
2. Download or clone this repository.
3. Open `project.godot` in Godot and press F5.

The web version in `docs/` needs a web server and won't run if you open `index.html` from a folder.

## Tests

After the first import (`godot --headless --path . --editor --import`), run:

```
godot --headless --path . --script res://tests/run_all.gd
```

Expect 1,320 passed and 0 failed.

## Contributing

Bug reports and playthrough notes are welcome as issues. Please open an issue before changing rules, balance or the save format. [AGENTS.md](AGENTS.md) explains how the code is arranged and what must stay true.

## Permissions

The game is free to play. See [LICENSE.md](LICENSE.md) for what you can share and what needs permission, and [THIRD_PARTY.md](THIRD_PARTY.md) for the software it includes.
