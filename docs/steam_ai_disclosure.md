# Steam content survey working draft

Check the final depot and store art against the [Steamworks survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey). This draft has not been submitted.

## Pre-generated AI content

> We used ElevenLabs to create prerecorded character voices and sound effects, including breathing, footsteps, heartbeats and creature sounds. The street dog was adapted from Mint’s AI-generated CC0 Shiba Inu model and rigged for this game. ChatGPT generated the menu, pursuit and fright music. AI assistants helped develop portions of the story and dialogue. These elements were prepared during development. The game does not use generative AI during play.

The dog source and checksum are in assets/textures/CREDITS.md. The developer
identified the three music tracks as GPT-generated. Keep the generation
record, check for external samples and review the final store art too.

## Live-generated AI content

None found. Procedural rendering and ordinary playback of recorded audio do not call a generative service.

## The production record (keep it)

The repository already keeps, for every generated file:

| What | Where |
|---|---|
| The text of each line, its emotion tags, speaker and scene | tools/audio/voice_script.json |
| Character to voice mapping (voice id and name) | voice_script.json `cast` |
| Japanese dialogue and Maya's spatial takes | story/text/text_table.json, tools/audio/gen_ghost_voices.py |
| Per recording: model, voice, settings, take, seed, plan, date | assets/audio/voice/voice_manifest.json |
| Each sound's prompt, length, loop, take | tools/audio/sfx_script.json |
| Per sound: prompt, model, take, source file, plan, date | assets/audio/sfx/sfx_manifest.json |
| Cut lines' recordings and their manifest entries | art_source/audio_raw/voice_unused/ |

The owner should keep the rest outside the repository:

- The ElevenLabs subscription receipts and billing record for every month in
  which audio was made. All of it so far is from December 2026.
- The audition takes that weren't picked, if wanted: they are only on this
  machine, in docs/snapshots/sfx_audition_el/ (git-ignored). The picked takes
  are byte-for-byte copies in assets/.

[ElevenLabs publishing guidance](https://help.elevenlabs.io/hc/en-us/articles/13313564601361-Can-I-publish-the-content-I-generate-on-the-platform) allows continuing commercial use of eligible paid-period output subject to its terms. Beta services are excluded. Keep receipts, service terms, voice permissions and evidence of model eligibility for the generation dates.
