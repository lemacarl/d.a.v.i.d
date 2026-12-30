# Shepherd King — Phase 1 Spec

Source: "Shepherd King: Game Script" (Claude Doc, rev 10, 2026-10-23). Values marked **[A]** are assumptions not in the script (balance numbers only, no story content); they need Andrew's approval. Items marked **[Q]** are blocking questions (see build-log.md).

## Global rules
- Run = one attempt at a chapter. Falling restarts the chapter's first stage with a random "David falls" line. Finishing a chapter unlocks the next.
- After each stage (except cutscenes) three Blessing cards; pick with left/right + OK. **[Q6]** whether the final stage of a chapter offers cards, and whether Blessings reset per chapter.
- Modes: **Normal** as written. **Shepherd**: enemies slower **[A: 60% speed]**, sheep wander less, David cannot fall, only tires and rests **[A: 3 s rest, then continues]**. **Lamb**: no enemies, no failure; walk, OK plays harp, gather sheep, narrator. **[Q1]** how Lamb handles Goliath/Saul/raiders.
- Hearts: **[A]** 3 max, 1 lost per hit, 1.5 s invulnerability.
- No mode or Blessing changes a story outcome.

## Stage-type catalogue
| Type | Used by |
|---|---|
| cutscene | 1.1, 1.5, 2.1, 2.3, 2.4, 3.1, 3.3, 3.4, 3.7, 4.1, 4.2, 4.8, 5.6, 5.7 |
| protect-flock | 1.2 (Nights 1–3) |
| boss | 1.3 Lion, 1.4 Bear, 2.6 Goliath, 3.9 Ziklag (rescue variant) |
| rhythm | 1.6, 3.2 (with spear dodge), 4.7 (arrow prompts) |
| stealth | 2.5 brook, 3.6 En-gedi, 3.8 Saul's camp |
| survival-camp | 3.5 (3 days) |
| battle | 4.3, 4.4 |
| war (long battles in parts) | 4.3b Zion, 4.5, 4.6, 5.1, 5.2, 5.4, 5.5, 5.6 |
| patience | 4.6 |
| search | 5.3 |
| **delivery** (new, **[Q2]**) | 2.2 road to camp (fits no listed type) |

## Chapter 1 — The Shepherd (1 Sam 16; 17:34–37)
| Stage | Type | Win | Lose |
|---|---|---|---|
| 1.1 | cutscene | all lines shown, tutorial prompts in order | — |
| 1.2 Nights 1–3 | protect-flock | night lasts 90 s; ≥3 of 10 sheep alive at sunrise | <3 sheep alive (before 90 s) → run ends |
| 1.3 Night 4 Lion | boss | 3 hits → drops lamb, 3 more → flees (6 total) | David out of hearts **[A: lion contact = 1 heart]** |
| 1.4 Night 5 Bear | boss | bear **[A: 6 hits; 2 hits when slipped on rocks count as one throw window]** → runs away | out of hearts |
| 1.5 | cutscene | lines + gold light + caption 1 Sam 16:7 | — |
| 1.6 Harp | rhythm | 60 s elapses; always completes | never fails |

Blessings, three for each pick: after `1-2-night-1`: Shepherd's Staff, Shepherd's Sling, Quick Feet; after `1-2-night-2`: Watchful Eyes, Song in the Night, Still Waters; after `1-2-night-3`: Save the Lamb, Strength of the LORD, Shepherd's Sling; after `1-3-lion`: Paw of the Lion, Strength of the LORD, Watchful Eyes; after `1-4-bear`: Skilful Hands, Strong Strings, Song of Peace.
Modes: Lamb — no predators, sheep gather, harp free-play, all cutscenes play. Shepherd — slower predators, David tires not falls; boss still ends in flee.

## Chapter 2 — The Hero (1 Sam 17)
| Stage | Type | Win | Lose |
|---|---|---|---|
| 2.1 | cutscene | lines shown | — |
| 2.2 road | delivery | reach camp within 2 min with ≥1 loaf | all loaves lost **[A: start with 3]**; timeout **[Q3]** |
| 2.3, 2.4 | cutscene | lines + caption 1 Sam 17:37 | — |
| 2.5 brook | stealth | collect up to 5 stones; scout sight → hide behind rock until it looks away | **[A]** scout sees David unhidden >1.5 s → David pushed back, no stone loss |
| 2.6 Goliath | boss | one hit on forehead during 2 s glow ends fight, Goliath always falls | stone miss uses one stone; 0 stones → restart from 2.5 with "Go back to the brook and try again." |
| 2.7 | cutscene | slow-mo, cut-away, THUD, no body shown | — |

Stones in boss = stones collected in 2.5 (0–5). **[Q4]**: 0 stones collected, and contradiction with "restart from chapter's first stage".
Blessings, three for each pick: after `2-2-road`: Jesse's Errand, Cheese for the Captain, Run to the Camp; after `2-5-brook`: Five Smooth Stones, No Heavy Armour, In the Name of the LORD.
Modes: Lamb — **[Q1]**. Shepherd — spear slower, stones never run out **[A]**.

## Chapter 3 — The Fugitive (1 Sam 18–30)
| Stage | Type | Win | Lose |
|---|---|---|---|
| 3.1, 3.3, 3.4, 3.7 | cutscene | lines shown; 3.3 interactive arrow watch **[Q5]**; 3.4 unlocks Goliath's Sword | — |
| 3.2 | rhythm + dodge | 3 successful dodges **[A]** → escape | **[A]** 3 spear hits → restart stage |
| 3.5 Stages 2–4 | survival-camp | day 1 food and water, day 2 people in trouble, day 3 drive Saul's soldiers off; 400 men at the end | soldiers who see David attack him; out of hearts replays the day; a soldier who reaches the cave scatters men |
| 3.6 En-gedi | stealth | reach Saul, choose: cut a corner of his robe, or strike him (that fails, try again) | **[A]** noticed → Saul wakes, reset position (no failure) |
| 3.8 camp | stealth | take spear + jug and reach far hill on dark path | **[A]** off-path/noticed >N s → return to path start |
| 3.9 Ziklag | boss (rescue) | untie the families and lead them to David's men within 3 min, keeping raiders away; every family adds a follower | timeout **[Q3]** or out of hearts; both restart 3.9 (not the chapter) **[A]**: a deliberate deviation from the global out-of-hearts rule, limited to the final Chapter 3 boss, so a young child never loses the whole chapter (hearts refill, the men David entered with are kept) |

Blessings, three for each pick: after `3-2-spear`: Michal's Warning, The Bed Trick, Slip Away; after `3-5-day-1`: Captain of the Cave, Holy Bread, Goliath's Sword; after `3-5-day-2`: Mighty Man, Shelter in the Cave, Watchmen; after `3-5-day-3`: Quiet Steps, Deep in the Cave, Quick Feet; after `3-6-en-gedi`: Deep Sleep, Abishai Goes Too, Goliath's Sword; after `3-8-camp`: Gift of Abigail, The Egyptian Guide, Goliath's Sword.
Modes: Lamb — no patrols/raiders, families follow David. Shepherd — patrols slow, sight time doubled.

## Chapter 4 — The King (2 Sam 2; 5–7)
| Stage | Type | Win | Lose |
|---|---|---|---|
| 4.1 | cutscene | 12 s quiet harp moment, OK goes on | — |
| 4.2 | cutscene | lines shown | — |
| 4.3 Jerusalem | battle | drive the Jebusites off, climb the water shaft, open the gate and walk in | spear strike or falling rock = 1 heart; out of hearts → restart stage |
| 4.3 The fortress of Zion | war | fight up to the tower, break the captain’s guard | out of hearts → last banner |
| 4.4 Well | battle | fight through to the well, draw water, bring it to David | out of hearts → restart stage |
| 4.5 Baal-perazim | war | break the shield wall and burn the idols | out of hearts → last banner |
| 4.6 Behind the camp | war | lead the men round behind the camp unseen | out of hearts → last banner |
| 4.6 Rephaim | patience | OK while all the treetops march, three times (windows 1.2 to 0.75 s); false signs light only some trees | three false starts or three missed signs in a row restart it; never in Shepherd or Lamb |
| 4.6 The chase to Gezer | war | three fields, to the gate of Gezer | out of hearts, 45 s over → last banner |
| 4.7 Ark | rhythm | arrow prompts for fixed duration **[A: 60 s]**; each hit adds a dancer | never fails |
| 4.8 | cutscene | lines + caption 2 Sam 7:16 | — |

Blessings, three for each pick: after `4-3-zion`: The Three Mighty Men, Break Through, Like Rushing Water; after `4-4-well`: The LORD Is My Shield, The King's Guard, Run Through a Troop; after `4-5-perazim`: Circle Round, Thick Leaves, Swift and Silent; after `4-6-behind`: Ask the LORD, Listening Ears, Behind the Trees; after `4-4-rephaim`: He Goes Before You, Side by Side, All the Way to Gezer; after `4-6-chase`: Harps and Cymbals, Linen Ephod, Shouts and Trumpets.
Modes: Lamb — no enemies. Shepherd — about half the enemies, one hit each, and David cannot fall.

## Chapter 5 — The King's Battles (2 Sam 8–10; 21–22)
| Stage | Type | Win | Lose |
|---|---|---|---|
| 5.1 The chariots of Zobah | war | make chariots crash into rocks, take the golden shields | out of hearts → last banner |
| 5.2 The Valley of Salt | war | reach the banner under arrows, hold it 90 s, blow the horn | out of hearts, the banner pulled down → last banner |
| 5.3 Lo-debar | search | talk to villagers **[A: 4]**, reach Mephibosheth's house | never fails |
| 5.4 Two armies at once | war | as Joab: save two lines, drive both armies off | out of hearts, a line broken → last banner |
| 5.5 The Jordan and Helam | war | cross the Jordan, beat Shobach’s chariot, then Shobach | out of hearts → last banner |
| 5.6 The last giant | war | tired David, then Abishai saves him from Ishbi-benob | out of hearts, 45 s over → last banner |
| 5.6 | cutscene | David's men kneel, the lamp is lit, caption 2 Sam 22:2 | — |
| 5.7 | cutscene | ending lines, Luke 1:32–33 caption, "The End…" | — |

Blessings, three for each pick: after `5-1-zobah`: A Banner for God's People, Abishai's Men, Over the Hot Sand; after `5-2-salt`: Ziba's Help, For Jonathan's Sake, The King's Messenger; after `5-3-lo-debar`: Be of Good Courage, Help One Another, Run to the Horn; after `5-4-two-armies`: He Trains My Hands, All Israel Together, Feet Over the Jordan; after `5-5-helam`: The Lamp of Israel, Abishai Is Near, Strength for the Weary.
Modes: as in Chapter 4. The 45-second clock of 5.6 also runs in Shepherd (decided by the owner); there the part only begins again.

## Acceptance criteria (testable, examples; full IDs in test plan at milestone start)
- AC-1.2a: Night 1–3 each end at 90 s ±1 s.
- AC-1.2b: Night won iff ≥3 of 10 sheep alive at sunrise (Normal); in Shepherd/Lamb a night can never end the run. In Normal a night also restarts the chapter if David is out of hearts (same restart as the sheep rule).
- Lamb keeps the story lines of the lion and bear stages (the narrator and David's "Hey!" line) even though no enemy appears (decision recorded, see Q1).
- AC-1.3: Lion drops lamb after exactly 3 hits and flees after 3 more.
- AC-1.6: Rhythm stage lasts 60 s and ends in the Saul line regardless of misses.
- AC-2.6: In every mode, a forehead hit during the glow ends the fight with the fall cut-away; no body drawn.
- AC-3.5: Every mode ends day 3 with 400 men; a soldier who reaches the cave scatters some until the next is driven off; the Narrator line plays on success.
- AC-ALL-1: Every stage completes using D-pad, OK, Back only.
- AC-ALL-2: Back pauses mid-stage; exits only from the title.
- AC-ALL-3: No Blessing alters any scripted outcome.
- AC-ALL-4: Every dialogue line, caption and reference renders exactly as in the script.
