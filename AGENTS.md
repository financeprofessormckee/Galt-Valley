# Working on Galt Valley

Read [README.md](README.md) first for how the game is played and tested. If you are testing as a first-time player, stop there and play.

## How the code is arranged

| Path | What it holds |
| --- | --- |
| `main.gd` | Runs the season and connects the models to the screen |
| `scripts/*Model.gd` | One system each: the farm, fishery, forest, mine, trust, debt and so on |
| `scripts/chapters/` | What each chapter asks for |
| `scripts/ui/` | The screens, pictures and music |
| `data/dialogue/` | What the characters say |
| `assets/` | Pictures and recordings |
| `tests/` | Headless tests |
| `docs/` | The web version, built by the owner |

## Rules

- `scripts/RandomEventsModel.gd` is the only source of chance.
- Models return dictionaries. Keep it that way.
- The game must keep working when a picture or recording is missing.
- Report a single bad line of dialogue in an issue instead of changing it. A full revision, one character at a time, is welcome as a draft pull request from lxr-token-coop members, following the coop's story notes for this game.
- Pictures, recordings and the license are changed by the owner. Report problems with them as issues.
- Some comments cite design documents (ROADMAP, DESIGN and others) that aren't in this repository. Ask in an issue if you need what one says.
- Leave `docs/` out of pull requests. The owner rebuilds it after merging.
- Add no analytics, accounts or network calls.
- Use only characters that the default font or `fonts/` can draw. A browser has no other fonts to borrow from, so anything else shows as an empty box.

## Before you submit

Run the tests listed in the README and report the results. If you changed a screen, open it in Godot and look at it.
