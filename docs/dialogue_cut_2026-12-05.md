# Dialogue cut, 5 Dec 2026

Owner, after hearing the voiced lines: "after applying all the voices i feel like
we have way too many dialogues we should reduce it". Offered three levels;
the owner chose **"Heavy: cut 25"**. 51 spoken lines became 26.

The rule: he speaks when it tells the player something, or at the big beats.
Repeats and lines that say what the player can see are gone.

## Cut (25)

| Where | Line |
|---|---|
| Stroll | Every night I open her chat... type something... delete it. |
| Stroll | A month. Not one word from her. |
| Stroll | Should've just said sorry. Why is that so hard? |
| Reading her message | Why didn't you just call me? Why send a message like that and disappear again? |
| Reading her message | Don't come looking for me. Yeah. Of course. |
| Reading her message | God, we're both so fucking stupid. |
| Reading her message | Just let her be okay. That's all. |
| At Shanti Niwas | Right... this is it. |
| Back-road colony gate | Locked this side too. |
| Back-road roadworks | This one as well. |
| Lobby | Some security... |
| Generator room, locked | You're kidding me... |
| Compound gate, locked | What? |
| Compound gate, locked | Who the hell locked this? |
| Lights cut out | Oh, you've got to be kidding me. |
| Puja's scream | That's Puja! I need to hurry! |
| Necklace in 307 | No way... |
| Scene 4, blood trail | No. No, no, no... please be okay. |
| Scene 4, waking in 103 | How the hell... |
| Scene 4, waking in 103 | Puja... |
| Scene 5, the creak | Must be someone on the second floor... |
| Scene 5, the creak | Whatever. I need to find that generator. |
| Scene 6, the guard | Oh god. Oh god, no... |
| Scene 6, the guard | He's dead... |
| Scene 6, the guard | What the hell is happening in this building? |

## Kept (26)

Another night walking around because I can't sleep. / ...Puja? / Seriously...
Maya's place? After a whole fucking month? / Come on, Maya. Please be home. /
Colony gate's shut for the night. / Dug up again. Of course. / Hello? / Still no
power... / Where the hell is the key? / I came through here. It was open. / Third
floor. Great. / HELP! (Puja) / Pu... Puja? / PUJA! OPEN THE DOOR! IT'S ME! / Why
is this here? / Blood... / Puja? PUJA! / Generator... where the hell is the
generator? / Ugh... fuck... / How did I get in here? / Of course. Basement. / The
circular... the generator's in the basement. / What was that? / Security? There
was nobody at that desk... / Uncle...? / Is it... gone?

The bracketed captions (sounds, "[Phone buzzes]") are not dialogue and stay.

## What changed with it

- The colony gate and the roadworks each have one remark now, at whichever end
  (main road or back road) the player reaches first. Before, each end had its
  own line.
- Delays: a line that is now first in its group got the delay of the line
  before it ("Come on, Maya" 0.6 s, "Where the hell is the key?" 0.3 s, "I came
  through here" 0.3 s, "Why is this here?" 0.3 s).
- Scene 5's "moving on" list is empty: the export stays, so a line can come
  back.
- The 27 recordings no line plays now (the 25 cut lines and two first takes)
  moved to art_source/audio_raw/voice_unused/ with their manifest entries.
  Godot ignores that folder; nothing was deleted, so a cut line can come back
  without paying for it again.
- Sources: tools/greybox/gen_street.py, gen_building.py, gen_sandbox.py
  (their scenes regenerated), levels/part1/part1.tscn,
  tools/audio/voice_script.json, and the three tests that list the lines.

## Decided: the message comes 10 s after his line

With one stroll line, Puja's message came about 6 s after the start (the
line, then `message_delay` 3 s). On 5 Dec 2026 the owner first said no to
a longer walk. Later the same day, after playing it, the owner asked for more:
"it should take more time ... bring it up like 10 seconds after the
dialogue". So `message_delay` is now 10 s of quiet walking after the stroll
line (levels/part1/prologue.gd); prologue_test checks it.
