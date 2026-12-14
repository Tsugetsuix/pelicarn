# Pelicarn video review prompt

Romke records one to four minutes of real play on his own PC (a new game from the title screen is the best clip) and gives it to a video-capable model together with the prompt below. The agent testers in "Pelicarn playtest brief.md" see the game at 1 to 2 frames a second on a software renderer, so this video review is where motion, screen clutter, pacing and feel get judged.

Save the answer as `playtests/round<N>_video_<model>.md`.

Copy everything inside the box:

```
You are reviewing a short screen recording (one to four minutes) of an unreleased indie game. Watch the whole video first, then watch it again and take notes. I want an honest, blunt review from the point of view of a 15 to 25 year old who saw this game on Steam for about 10 to 13 US dollars and is deciding whether to buy it, or who just bought it and is playing the first minutes. Do not be polite. Vague praise is useless to me; specific complaints with timestamps are gold.

About the game (so you know what it is trying to be, not to make you kinder): Pelicarn is a cosy wildlife rescue game. You crew a steampunk airship shaped like a pelican, fly between islands, sneak up on injured wild animals, give first aid, carry them aboard, care for them in pens on deck and release them. It aims for a bright, chunky, warm stylized 3D look and a calm mood. It is made by one person with no coding experience using AI. The clip may start at the title screen or in the first minutes of a new game, where a guide character called Wren is supposed to walk the player through the first rescue.

Please answer in exactly this structure:

1. First 10 seconds
   What do you think this game is, and who it is for, judging only by the first 10 seconds? What caught your eye first? Would you keep watching a trailer or store clip that started like this?

2. Timestamped notes
   A list of at least 12 moments, each as "m:ss - what you see - good or bad - why". Cover everything you notice: visuals, camera, UI, text, characters, animals, movement, effects, pacing.

3. Visual clutter and readability
   - Is it clear at every moment where the player is, what they should look at and what they can interact with?
   - List every effect or element that competes for attention or makes the screen busy (for example light shafts, haze or fog, swirling or particle effects, grass, glow, outlines, floating text, icons, pop-ups). For each: keep, tone down or remove, and why.
   - Does the game have its own visual identity, or does it look generic? Is the colour palette coherent?
   - Can you read every piece of on-screen text in the time it is shown? Note any text that disappears too fast, covers something important or is too small.

4. Is the start guided?
   - Would a new player know what to do in the first minute without reading anything outside the game?
   - If a character talks to the player: do they wait for the player, face them, and stay long enough to be read? Or do they talk and walk off?
   - Does the game give away too much too early (for example rewards, discoveries or unlocks that happen just by standing there), so nothing feels earned?

5. Pacing and feel
   - How much of the clip is the player doing something meaningful versus walking, waiting or reading?
   - Does movement look good: speed, camera smoothness, animation, weight? Do the animals look alive?
   - Anything that looks wrong physically: walking through walls, glass or objects, floating, clipping, popping, jitter, sliding feet, objects in the wrong place.

6. What feels good
   The three best things in the clip, most important first. Be specific.

7. What feels bad
   The five worst things, most important first, each with a timestamp and a concrete fix.

8. What would make a player quit
   Name the single moment in this clip where a real player is most likely to lose interest, close the game or refund it, and why. Then name anything else that could push them away in the first 10 minutes if what you see continues.

9. Scores (1 to 10)
   Anchors: 1-2 broken, 3-4 poor, 5-6 fine for a hobby project, 7-8 good enough to sell at about 10 dollars, 9-10 better than most paid games of this kind. One sentence of reason for each.
   - First impression
   - Visual clarity (how easy the screen is to read)
   - Visual appeal
   - Guided start / onboarding
   - Pacing
   - Feel (movement, camera, animation)
   - Overall

10. Buyer verdict
   - Would you buy it today based on this clip? Yes or no.
   - Fair price today in US dollars (0 if you would not buy).
   - What would have to change in this clip for you to buy it at 12 dollars?

11. Summary line (one line, exactly this shape, so I can compare reviews):
   video_review: first=, clarity=, appeal=, onboarding=, pacing=, feel=, overall=, buy=yes|no, price=, quit_at=m:ss

12. Compared with the last clip (only if a previous review is pasted below this prompt; otherwise skip)
   Without rereading your earlier scores first, list what got better, what got worse and what is still the same, each with a timestamp from this clip. Then give one line: "better / same / worse overall, because ...".

Judge only what is in the video, not what the game might become. If something is not shown, say "not shown" instead of guessing. Do not assume anything was fixed or changed; judge what you see.
```

## Notes for Romke

- Re-recording after fixes: record the same thing as last time (title screen into the first rescue), so the two clips compare. Paste the prompt, then optionally your previous review below it so the model fills in section 12. Don't tell it what was fixed: that keeps it honest.

- Record at the size you normally play (1080p is fine), with sound if possible. A clip that starts at the title screen and runs into the first rescue tests the opening best.
- If you want a second clip later (for example flying the ship or caring for an animal in a pen), the same prompt works; just say in one line what the clip shows.
- Things already known from your own play on 2026-12-14 (so you can see whether the model catches them): busy screen (light shafts, green haze, "tornado" swirls, dense grass), three species discovered just by spawning in, Wren talks and runs off before you can read her, and you can walk through the pen glass.
