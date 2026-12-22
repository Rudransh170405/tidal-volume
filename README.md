# TIDAL VOLUME

*You have to breathe for him. Something else is breathing too.*

![Title](docs/title.png)

A first-person psychological horror game made in **Godot 4** (GL Compatibility renderer, runs on modest hardware).
One night, one house, one bag you must not stop squeezing. A first playthrough should take around 20 minutes. There are three endings, and once you've seen one you can replay just the last minute from the title screen.

> **Content:** medical dependency, neglect, guilt, coercive caregiving, death of family members. No strobing lights. **Loud jump scares**, which can be turned off in Settings.

## Play

1. Install [Godot 4.4 or newer](https://godotengine.org/download) (built and tested on 4.6.1).
2. Import this folder in the project manager and press **F5**.

Wear headphones.

| | Keyboard / mouse | Gamepad |
|---|---|---|
| Move / look | WASD, mouse | sticks |
| **Squeeze the bag** (hold, release when full) | left mouse or Space | right trigger |
| Interact / ask / continue | E | A |
| Torch | F | Y |
| What I know (rules and story so far) | Tab | X |
| Put the bag down | Q anywhere, or E on its hook | B, or A on its hook |
| Choose a line | W / S + E, or 1–3 | left stick + A |
| Pause | Esc | Start |

## The mechanics (light spoilers)

- **Borrowed breath.** Your brother's ventilator is dead, so you breathe for him by hand. Something in the hall moves by exactly the volume of each breath you give, and only then. Keeping him alive is what brings it closer. Stop, and it is a statue, and he is dying.
- **Two ways to hold it off.** From the bed, cover his eyes and it slides back. At the telephone, say no one is here and it starts again from the ladder.
- **The hose.** It reaches the bedroom door and one step of hall. Everything else in the house costs him air. The oximeter's beep falls in pitch as he does, so you can hear how he is from any room.
- **Testimony.** What you tell the emergency operator becomes true. Lies send the thing away, and the house removes whatever you denied. Some things you deny come back closer.
- **The letterboard.** He can blink. You move a finger over the letters; he tells you when. You have to keep him breathing while he spells.
- **Struck from the record.** There is no game over. When something goes wrong the narrator corrects her statement, and you do it again. Until the last minute, when she can't.
- **The interface lies.** Not often.
- **It knows how long you've been gone.** Quitting is called *Put the bag down*. The title screen counts from there.

Full spoilers, story and design reasoning: [docs/DESIGN.md](docs/DESIGN.md).

## Project layout

| Path | What |
|---|---|
| `scripts/director.gd` | the whole story, in order, top to bottom. Start here to change dialogue or pacing |
| `scripts/bag.gd`, `scripts/walker.gd` | the two halves of the core mechanic, with the tuning constants at the top |
| `scripts/house.gd` | the house, and what each lie erases (`DENIALS`) |
| `scripts/scares.gd` | every jump scare, glimpse and interface lie |
| `scripts/hud.gd` | breath gauge, distance bar, markers |
| `scripts/letterboard.gd`, `ivo.gd`, `player.gd`, `hose.gd`, `ui.gd`, `main.gd` | what they say |
| `scripts/state.gd`, `sfx.gd` | autoloads: save file, key bindings, audio |
| `tools/*.py` | generate every model, sound and texture from code (`pip install numpy scipy scikit-image pillow`) |
| `tests/` | a harness that plays the full game by itself, and a save-file test |

The scene is assembled in code when the game starts, so the editor's 3D view of `main.tscn` is empty. Run it to see the house.

## Tests

```bash
godot --headless --fixed-fps 60 --path . -- --autoplay=speak
```

Endings are `speak`, `wait` and `lie`. Append `,deny`, `,fail`, `,twice`, `,at:pages`, `,at:loft`, `,at:final` or `,shots`. Exit code 0 means that ending was reached by actually walking and pressing keys. `--autoplay=checks` runs checks on every interactable in the house (reachable, tapped, held, mashed, and while someone is talking) and the oximeter count. Debug builds only; it never touches your save.

## Credits

Code, models, sounds and textures are original to this project. Fonts: Special Elite (Apache 2.0) and Reenie Beanie (OFL), licences in `assets/fonts`.
