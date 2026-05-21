# v32 Web Parse and Unknown Winner Handling

- Overall cards are compact, 4 per row on wide screens.
- Overall page no longer exposes class breakdown expansion; class breakdown remains in Daily Matches only.
- Spider card uses a stable radar axis order: Aim, Damage, Survival, Teamwork, Objective, Consistency.
- Backend chooses main class by class contribution from class_breakdown instead of a restart/warmup class.
- Winner: Unknown rounds are hidden by default because these are usually map restart / warmup fragments.
- Settings includes a checkbox to show those rounds, labelled as Unknown (Might be map restart).
- Included the user-updated SourceMod plugin file supporting accuracy/headshots/64 players.
