# Design notes — FULL SPOILERS

## What it is really about

Nell Marsh is Carer of the Year. Nine years ago her brother Ivo fell from the loft ladder the night before he was going to leave home. He asked her to ring someone. She sat at the top and waited forty-one minutes. The fall didn't do this to him; the waiting did.

He is awake, he has always been awake, and he can blink. She has always known.

So the thing in the hall is not hunting the player. It has no mouth, it holds a hand to its ear, and it has never once turned round. It is Ivo's wish to speak, walking to the telephone on the only breath he's given. **The "failure" the player spends the game preventing is the truth being told.** The monster is the victim. The monster-hunter is the monster.

Nell's one weapon is waiting, so the game's most dangerous input is *no* input.

## Why each mechanic exists

| Mechanic | On first play | What it meant |
|---|---|---|
| It moves only when you give a breath | care attracts danger | keeping him alive is what keeps the truth possible |
| Denial on the phone resets it | a tool | she has been erasing him from the record for years |
| The house loses what you deny | eerie | the lie costs her the world, piece by piece |
| SPEAK is written down as SLEEP | a glitch? | she always mishears on purpose. The player spelled it themselves, so they *know* |
| "No. That isn't how it went." | a checkpoint | the whole game is a statement, being edited |
| Hold E to wait, 41 seconds | a cutscene with a button | you may let go. Nothing else happens until you do it. You did it |
| Title counts since you quit | a joke | you left him too |

## Beats

| Clock | Beat |
|---|---|
| 02:19 | Power cut. Learn the bag. First call: *forty-one minutes*. |
| 02:26 | Something breathes in after you. Something falls down the ladder. |
| 02:33 | Errand past it: tea tin, Mam's room, the notebook. |
| 02:38 | The letterboard. |
| 02:42 | Second call. Keep him going; it heads for the phone; deny or be struck out. |
| 02:54 | The loft, nine years ago. |
| 02:59 | One minute left. The choice. |

## Endings

- **speak** — breathe for him and let it reach the telephone. He spells S H E W A I T E D. You ask if he forgives you. He blinks once. You wait. He blinks again.
- **wait** — don't squeeze. Nothing in the house ever moves again. The power comes back on for nobody.
- **saint** — get to the phone first and say there's no one here. Then you are lying in the bed, looking up at her, and the only thing you can do is blink. "It's only a reflex."

A second playthrough changes the objectives: *Breathe for him* becomes *Keep him quiet*.

## Tuning

`bag.gd`: `LAST` (seconds from full to empty), `GIVE` (air per breath).
`walker.gd`: `STEP` (metres per full breath). About 18 full breaths from ladder to phone, fewer after each denial.
`director.gd`: breath counts in `until(... bag.given >= g + n)` set how long each stretch lasts.

## Portrayal

Ivo is a person, not a scare. He is never the threat, he has the only true lines in the game, and the horror is what was done to him. Keep it that way when adding content.

## Where it could go next

- Recorded voices for Nell, Ivo and the operator (subtitles already drive the timing in `ui.say`).
- Replace the box furniture with modelled props; positions are in `house.gd`.
- A middle act for Mam: her death is only told through the bell.
- Playtest with people who haven't read this file. The two things to watch: do they notice it ignores them, and do they let go during the forty-one seconds?
