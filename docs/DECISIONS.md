# Decisions waiting for the owner

Written 2026-12-01. Every question the plan files leave open, in one
place, each with a recommendation. Answer in any form ("1 yes, 2 no, 7:
the second") and the answers are written back into the plan each came
from.

How to read it: **bold** is the question; *Recommended* is what the plans
do if you say nothing; the last line names what waits on it.

---

## A. Blocking work that is close

These hold up steps the implementing session will reach soon.

1. **Far fights in coarser steps?** Zones two or more exits from you
   would run every fourth tick. Fights there are fair (a test demands win
   rates and progress within 10% of the full rules) but resolved in
   steps of a fifth of a second.
   **Answered 2026-12-01: yes.** It takes the tick from about 10 ms to
   about 4. `docs/SPEED.md` S5 may be built without asking again.

2. **Simpler rules far away?** Zones four or more exits from you would
   run by a table made from the real rules, and switch to the full rules
   before you can see them. The one loss: adventurers of opposite sides
   do not fight each other there.
   **Answered 2026-12-01: yes.** Built after S5 has been played with for
   a while. Fights between the sides in those far zones are left out, as
   planned (not asked for). `docs/SPEED.md` S7 may be built without
   asking again.

3. **How big should the world get?** Today: 82 zones, 600 adventurers at
   the peak.
   - About the same: stop the speed work after S6.
   - Two or three times: S7 is needed.
   - Ten times: compiled code (S9, S10), which needs build tools
     downloaded and a build per platform.
   **Answered 2026-12-01: size should not cost anything.** Two steps
   were added for that and agreed: `docs/SPEED.md` S7b (far zones worked
   out only when something needs them) and S7c (saving only what
   changed, maps loaded on demand). With them the world can be as large
   as there is content for. Compiled code (S9, S10) stays unplanned
   unless many more characters are wanted around you at once.

4. **Who draws the art?**
   - The script, as now (no downloads, consistent, slow to make
     beautiful).
   - You or an artist draw the pieces that matter most by hand (the
     player's gear, bosses), the script the rest.
   - An image tool.
   **Partly answered 2026-12-01:** the owner sent reference pictures and
   asked for the whole gear art to be designed: `docs/GEAR_ART.md`. The
   tool draws the sample sheet (its step G0); who draws faces and boss
   pieces is decided on seeing it. Any single picture can be replaced by
   a hand-drawn one later.

5. **The Antidote: remove it?** You said "no antidote potion"; the
   alchemist's Antidote already existed. Cure Poison and Break Free now
   cover poison.
   *Recommended: remove it (FIXES F9), as you said.*
   Done 2026-12-01: removed (`docs/FIXES.md` F9).

6. **Commit about 1,000 missing `.import` files?** Godot expects them in
   git; earlier art runs skipped them.
   *Recommended: yes, once.*
   Done 2026-12-01: committed (`docs/FIXES.md` F10).

---

## B. Balance

Numbers only you can judge by playing.

7. **Frenzy:** a third more blows for 10 seconds of every 30, for 8%
   health and 30 stamina. Measured: it roughly pays for itself, no more
   (warrior slightly ahead, gladiator slightly behind).
   *Recommended: lower the health cost to 5%.* A technique that only
   breaks even will not be used.
   Waits: nothing; one constant.

8. **The gladiator at level 1** deals 1.46 times the warrior's damage;
   the target is 1.2 to 1.45.
   *Recommended: leave it.* It is 0.01 over, at level 1 only.

9. **The early game is hard.** With every skill at 0, the warrior ends
   five wolves at 8% health and dies about three times on the bandit
   quest.
   - Lower early creatures' damage.
   - Lower the first quests' creature levels (bandits are level 5).
   - Leave it.
   *Recommended: the second.* The creatures stay dangerous later; only
   the first hour eases.
   Waits: a balance pass.

10. **Bosses and paralysis:** they resist it (half as long). Immune
    instead?
    *Recommended: keep resisting.* Immunity would switch the gladiator's
    main tool off in exactly the fights that matter.

11. **Skill caps** reach 100 at level 50. The genre's reference reaches
    100 at level 40.
    *Recommended: keep 50.*

12. **Should a skill point also give character experience?** The
    genre's reference gives 50 a point; we give none.
    *Recommended: no.* It would speed levelling for crafters and change
    every balance number.

---

## C. Items (`docs/ITEMS.md`)

13. **The class table of gear** (its section 3.3): yes as drawn? Where
    it differs from ImperiumAO: gladiator and hunter in lighter armour,
    with few or no shields.
    *Recommended: yes.*
    Waits: ITEMS I1 (gear families).

14. **Drop chances:** 0.5% for a common creature's signature piece, 3%
    for a mini-boss's, 4% for each top piece on a boss.
    *Recommended: keep.* At 0.5% a piece takes about 200 kills.

15. **How much better is better?** A crafted ("fine") piece is half a
    tier above the sold one; a dropped ("signature") piece a whole tier.
    *Recommended: keep.* Enough to want, not enough to make shops
    pointless.
    Waits: ITEMS I4 and I5.

---

## D. Classes and spells

16. **Order of the new classes:** berserker, priest, monk, necromancer,
    mercenary, bard, druid.
    *Recommended: keep, but the mercenary second.* It is a warrior class
    and nearly free once the berserker exists; the necromancer and bard
    wait on summons and instruments.

17. **Army gear for the new classes:** their own axes and armours, or
    the nearest existing kind?
    *Recommended: the nearest existing kind.*

18. **The wanderer has no signature spells.** Give it one?
    *Recommended: yes, one.* Every other class with mana has some.

19. **Scroll prices:** nearly free at the bottom, about 10,000 gold at
    Magic 100.
    *Recommended: keep until someone has played to Magic 50.*

20. **Spell names:** all proposals. Rename any you dislike; nothing
    waits on it.

21. **Which boss or special creature heals itself, if any?**
    *Recommended: one, the Catacomb Warden (an undead boss, level 26): it
    suits it, and it comes early enough to teach the idea.*
    Waits: `docs/AI.md` A9 (optional).

22. **Gladiator's two-hand combos:** build them, or keep the class to
    paralysis?
    *Recommended: not now.* The class works; the spell plan gives it
    more.

---

## E. Art (`docs/ART.md`)

23. **How close to ImperiumAO?** The plan follows its style and draws
    everything anew.
    *Recommended: as planned.* Closer than style means copying, which
    the project rules forbid.

24. **Its old look or its new one?** 2015: heavy stone and iron,
    blackletter, parchment. Today: near-black, thin brass, clean
    capitals.
    *Recommended: today's for the interface (planned), the older,
    earthier one for the world itself.*

25. **Big bosses:** only drawn big, or standing on several tiles?
    *Recommended: only drawn big.* Several tiles touches movement, path
    finding and every "beside" rule.

26. **Bodies:** one shape per gender, or per race too?
    *Recommended: one per gender, with the dwarf and gnome drawn
    shorter by scaling.* Per race multiplies every piece of gear by
    five.

27. **Start with worn gear** (R2) straight after the pipeline (R1)?
    *Recommended: yes.* It is the step that most changes how the game
    feels.

---

## F. Mounts and travel (`docs/MOUNTS.md`)

28. **A swimming mount**, like the reference's sea turtle?
    *Recommended: later.* Boats already cover water.

29. **Paid flights** between far places?
    *Recommended: no.* Ship tickets do this job.

---

## G. The world over time

30. **What changes while you are away?** Respawns only, or also prices,
    weather, events, creatures growing stronger?
    *Recommended: what already happens (adventurers level, events run),
    nothing more for now.*

31. **Your Mac only, or a hosted server?**
    *Recommended: your Mac only.* A server is a different project.

32. **Hunger and thirst?** The interface left room; the rules have
    none.
    *Recommended: no.* Food already gives a bonus; a need would be a
    chore.

33. **New skills:** which first, and keep Leadership and Stealing out?
    *Recommended: keep both out* (no thief class; teams need no
    Leadership skill). Order as the classes need them.

34. **Trading and duels with adventurers?** The question box that asks
    "Team up?" could offer them.
    *Recommended: duels later, trading no.* Trading needs prices an
    adventurer can reason about.

---

## H. Housekeeping

35. **`assets/` is large in git** (about 1,900 files).
    *Recommended: leave it until the art plan's pipeline (R1) packs
    sprites into sheets.*

36. **The README's key table** is roughly current.
    *Recommended: bring it up to date when the next keys are added.*

---

## Already decided, listed so nobody asks again

- The first set of 57 spells is built; the other 36 wait.
- Spells gate by level for now; the Magic gate comes with SPELLS S0.
- Boss mounts: 1% a kill, the three chosen in MOUNTS 3.4.
- No rogue; rogues in old saves become assassins.
