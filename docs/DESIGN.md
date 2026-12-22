# Design notes — FULL SPOILERS

## What it is really about

Nell Marsh is Carer of the Year. Nine years ago her brother Ivo fell from the loft ladder the night before he was going to leave home. He asked her to ring someone. She sat at the top and waited forty-one minutes. The fall didn't do this to him; the waiting did.

He is awake, he has always been awake, and he can blink. She has always known.

So the thing in the hall is not hunting the player. It has no mouth, it holds a hand to its ear, and it never turns round until the last minute. It is Ivo's wish to speak, walking to the telephone on the only breath he's given. **The "failure" the player spends the game preventing is the truth being told.** The monster is the victim. The monster-hunter is the monster.

Nell's one weapon is waiting, so the game's most dangerous input is *no* input.

## Why each mechanic exists

| Mechanic | On first play | What it meant |
|---|---|---|
| It moves only when you give a breath | care attracts danger | keeping him alive is what keeps the truth possible |
| Denial on the phone resets it | a tool | she has been erasing him from the record for years |
| The house loses what you deny | eerie | the lie costs her the world, piece by piece |
| SPEAK is written down as SLEEP | a glitch? | she always mishears on purpose. The player spelled it themselves, so they *know* |
| "No. That isn't how it went." | a checkpoint | the whole game is a statement, being edited |
| Covering his eyes | a defence | she blinds the only person who could tell |
| Hold E to wait, 41 seconds | a cutscene with a button | you may let go. Nothing else happens until you do it. You did it |
| Title counts since you quit | a joke | you left him too |

## Chapters

| Clock | Chapter |
|---|---|
| 02:19 | **1. The bag.** Power cut, the breath gauge, first call: *forty-one minutes*. |
| 02:26 | **2. Something in the hall.** It arrives. Nell writes down the rules. You practise both defences: cover his eyes, lie to the telephone. |
| 02:33 | **3. Mam's room.** Key, notebook: Ivo is awake. |
| 02:38 | **4. One for yes.** The letterboard. SPEAK becomes SLEEP. |
| 02:42 | **5. Three pages.** Ivo's old room, the front room, the bathroom. The pages say it plainly: Nell was there; twenty minutes would have saved him; she took forty-one; then Mam found out. |
| 02:54 | **6. The loft.** Nine years ago. Hold E to wait. |
| 02:59 | **7. The last minute.** |

## The rule flip

Six chapters teach that letting It reach the telephone, or letting Ivo's air run out, means starting again. Both are endings in chapter 7, so the game has to un-teach that or nobody will find them:

1. It turns and looks at you, for the only time, and Nell names it: Ivo.
2. The operator says "I've put my pen down. No more starting again." The resets were always Nell editing her statement; now she can't.
3. The bar changes from red to blue and reads LET HIM GET THERE.
4. A page lists all three choices as endings.
5. The objective names the path you're on, live, and says how to change your mind.

Nothing in the finale resets.

## Endings

- **speak: ONE FOR YES.** Keep squeezing and let him reach the telephone. He spells S H E W A I T E D. You ask if he forgives you. He blinks once. You wait. He blinks again.
- **wait: FORTY-ONE MINUTES.** Stop squeezing and stay in the room. Nothing in the house ever moves again. The power comes back on for nobody.
- **saint: CARER OF THE YEAR.** Get to the telephone first and say there's no one here. Then you are lying in the bed, looking up at her, and the only thing you can do is blink. "It's only a reflex."

## Scares

`scares.gd` has three kinds: `face` (loud, in the lens), `glimpse` (a figure that goes the moment you've really seen it) and mischief (the interface lying). Keep the faces rare. Each one follows something quiet: closing the notebook, "it's a reflex", taking your hand off his eyes for the third time, the empty floor in the loft.

A second playthrough changes the objectives: *Breathe for him* becomes *Keep him quiet*.

## Tuning

`bag.gd`: `LAST` (seconds from full to empty), `GIVE` (air per breath).
`walker.gd`: `STEP` (metres per full breath). About 18 full breaths from ladder to phone, fewer after each denial.
`director.gd`: `breaths(n, label)` sets how long each stretch lasts. `COVER` is how far covering his eyes pushes it back.

## Portrayal

Ivo is a person, not a scare. He is never the threat, he has the only true lines in the game, and the horror is what was done to him. Keep it that way when adding content.

## Where it could go next

- Recorded voices for Nell, Ivo and the operator (subtitles already drive the timing in `ui.say`).
- Replace the box furniture with modelled props; positions are in `house.gd`.
- Playtest with people who haven't read this file. The two things to watch: do they notice it ignores them, and do they let go during the forty-one seconds?
