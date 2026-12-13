# Pelicarn UI overhaul and "alive" pass (2026-12-13)

Romke, after playing the PR 19/20 build: the art is better, but the game is
"a bit of a clusterfuck": it feels static, and you get overwhelmed by text
boxes and blinking popups. The UI needs a definitive overhaul. He asked for
outside opinions first, then a new version built without check-ins.

## What was wrong (measured on the build before this pass)

- Up to 14 separate text sources on screen at once in the first minute
  (clock, goal bar, 3 chips, a stack of 4 toasts, tutorial step card, tip
  card, Wren's chatter box, an 11-key controls strip, floating world labels
  such as "Loose feathers", "Workshop", "Lamp", "Feeding bowl", and word
  floaters such as "splish", "nom", "zZ", "Splash!", "Noted!").
- The same instruction said up to five times (goal bar, toast, step card, tip
  card, marker), and goal bar and step card often disagreed.
- Every corner of the screen was always taken.
- Menus were "debug menus": the notebook a wall of coloured text, the map a
  list of buttons, the workshop a list of grey buttons.
- Static: the camera never reacts (no framing, no shake, no pull-in), events
  are told in words instead of shown, panels pop in with no motion.

## Outside opinions

Two outside reviewers looked at the same 15 screenshots and the code: a Fable
5.2 reviewer (UI/UX and game feel) and a Sonnet 5.5 reviewer (cosy co-op UI
designer). Earlier rounds used Astra, Neon/Carbon, Codex and Gemini, which
threads can't reach; Romke can still run those himself with the playtest
brief. Where the two agreed, that is what was built:

- Normal play shows (almost) nothing. One prompt next to the thing you look
  at, nothing else permanent.
- One notification channel, short, merged, never a stack.
- Tutorial cards and the controls strip go; tips only after you fail or
  hesitate, as one short line with a key cap.
- No floating name labels; the prompt names the thing when you look at it.
  No word floaters ("splish", "Splash!", "Noted!"): sound, puffs and motion.
- New species and field notes are a notebook "stamp", not a sentence.
- Dialogue as subtitles near the bottom with the camera turning to the
  speaker, not a big box.
- Notebook as a two-page spread (species grid + one species page), the map
  as a drawn chart, the workshop as cards.
- A paper-and-brass field-kit look instead of dark rounded boxes.
- Feel: context camera (crouch pull-in, speaker framing, catch punch), catch
  and escape as moments, arrival title on docking, a sleep fade with a new-day
  title, panels that open with motion and a sound.

Where they differed: Sonnet keeps a small clock always visible, Fable shows
nothing. Built: a tiny sun/moon dial with the time, no panel (bedtimes matter
to play). Fable wants the morning report as a slate on deck; built as a small
folded note that slides in and leaves by itself.

## The rules (for anyone adding UI later)

1. **Normal play:** the time dial (top left, small) and nothing else.
2. **Objective line:** top left under the dial, plain text with a shadow, no
   panel. It shows for 6 s when the goal changes, when you close the
   notebook, and when you stand still for a while; otherwise it is hidden.
   It names the situation, never the keys (catch tips after a scare are the
   one exception).
3. **Hint line:** under the objective, one key cap and a few words, only when
   the tutorial or a tip needs it. Never more than one.
4. **Prompt:** key cap + verb, floating just above the thing you look at.
5. **Feed (one channel):** one short slip at the bottom centre, 3.5 s, equal
   messages merge ("x2"), at most 2 waiting, old ones dropped.
6. **Stamps:** new species and field notes stamp into the notebook corner at
   the bottom right, never as a sentence.
7. **Subtitles:** crew chatter and dialogue at the bottom centre.
8. **Status chips** (supplies, reputation, notebook count) only appear for a
   few seconds when the number changes, and in the notebook.
9. **Nothing in the world is a word**, except player name tags online,
   "?" / "!" over a startled animal, and real info floaters ("+3 supplies").
10. Any new screen uses `HudStyle.page()` and opens with `HudStyle.open_anim()`.

## Files

- `scripts/ui/hud_style.gd`: palette (paper, ink, brass, verdigris, signal),
  `chip()`, `page()`, `paper_button()`, `open_anim()`.
- `scripts/ui/hud_feed.gd`: toasts, stamps, subtitles.
- `scripts/ui/hud_objective.gd`: time dial, objective line, hint line, status
  chips.
- `scripts/ui/hud_prompt.gd`: the prompt over the focused thing.
- `scripts/ui/hud_tutorial.gd`: turns the Tutorial's steps and tips into the
  hint line and subtitles (no cards).
- `scripts/ui/hud_moments.gd`: arrival title, sleep fade and new-day title.
- `scripts/ui/notebook_screen.gd`: the field notebook (Tab).
- `scripts/ui/world_quiet.gd`: hides floating name labels (group
  `name_label`).
- `scripts/player/camera_feel.gd`: context camera and shake.
