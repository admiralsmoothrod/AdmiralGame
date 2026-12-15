# Admiral Game — Design

This is the target. Future changes should move the game toward this document. The build in the repository is an early combat prototype. It is not the game described here, and it should not grow more arcade systems unless those systems serve this design.

## North star

You start as a new admiral in a very small ship, with a handful of crew and primitive weapons. Combat, salvage, and trade slowly buy you a better ship. Better gear and bigger hulls sit in more dangerous water, so reaching the port that sells them is the risk. Some of that gear will not fit a lesser ship at all. Some of it will fit and make the ship worse in other ways. Sinking an enemy can drop gear too. The point is structure and choice: specialize so a small ship can hit above its class, at a cost, or stay in familiar water and upgrade with less risk. Temporary power-ups are not the progression.

The owner's framing, kept as the source of that goal:

> Generally you start small and slowly upgrade through combat to take on larger and larger ships. Procedural maps with ports that you can trade loot or money for upgrades and bigger ships. Ports with better stuff are in areas where bigger and more dangerous ships reside, so there is a risk vs reward to going to new ports and trying to get gear that hits above class; it's even more of a gamble because some gear won't be compatible with a lower level ship. Sinking ships have a chance to drop gear as well. The idea is starting as a new admiral in a small ship, with a selection of 3-5 ships with different abilities and weapons. A very small ship with capacity for Admiral and 3-4 crew. Primitive weapons: one ship with a small slow forward-firing cannon, maybe one that only does broadsides with ballista-type weapons, etc. I want to be able to specialize ships to have some chance of being able to hit above their level at risk, or just grind similar-level ships to upgrade with less risk. Less "power ups" and more structure and choice to making a better ship.

## Pillars

1. **The ship is a build.** Hull, weapons, crew, and cargo are choices you live with. A better admiral is a better-fitted ship, not a higher fire-rate timer.
2. **Small can punch up, at a cost.** Over-class gear and risky tactics are allowed. They are never free.
3. **Risk sits on the map.** The good port is in worse water. You can refuse the trip and grind safer prey.
4. **Loss means something, and the player picks how much.** Sinking rules are chosen when the admiral is created.

## The admiral's loop

1. Create an admiral and choose how sinking works.
2. Choose one of a few starter hulls. Each hull fights differently.
3. Sail a procedural sea. Fight ships near your class, or push outward.
4. Salvage goes into the **hold**. It is not yours until you dock. Gear dropped by a wreck is the same: it sits in the hold until port.
5. At a port, sell loot, buy gear, refit mounts, change hulls, hire or heal crew, and take contracts.
6. Repeat, farther from home, against larger ships, toward ports with better stock.

Gold you have already banked is not the same thing as cargo still in the hold. That split is what makes the trip back to port the risky part.

## Sinking

Chosen when starting a new admiral. Three modes:

| Mode | What you lose | What you keep |
| --- | --- | --- |
| Ship and cargo | The hull you were sailing, and everything in the hold | Gold already banked, and unlocks |
| Cargo only | Everything in the hold | The ship, what is fitted on it, gold, unlocks |
| Permadeath | The admiral | Nothing of that admiral. Start a new one |

These three are decided. What "fitted" versus "in the hold" means for a weapon that was mounted, and whether crew survive mode 1 or 2, is not decided. See open questions.

## Gear and class

Gear that hits above a ship's class is a mix, **per item**, not one global rule.

- **Hard lock.** The item cannot be mounted on a ship below its class. The port can still sell it. You need a bigger hull.
- **Penalty fit.** The item mounts, and the ship pays for it. The penalty depends on the item.

No item is both a free upgrade and an over-class gamble. If it fits a lesser ship with no downside, it is not over-class.

## Proposed design

Everything in this section is a proposal for the owner to confirm. It is how the vision can be built. It is not a decision yet.

### Ships as builds

A hull is not a pile of stats. It has:

- **Mounts**, each with a firing arc: bow, port broadside, starboard broadside, or stern. A bow cannon means you aim the ship. A broadside means you sail across the target.
- A **tonnage** budget. Guns, sails, and stores have weight. Over the budget and the hull will not take the fit.
- **Crew capacity.** The admiral plus 3 or 4 crew on the smallest ships. More crew on larger hulls.
- A **cargo hold**, separate from fitted gear. Salvage and trade goods live here until you dock.

A piece of gear is compatible when its mount size fits, its weight fits the budget, and it has the crew it needs. A penalty fit that is allowed anyway can slow the turn, lengthen the reload, or tie up crew who then cannot repair or trim sail.

Class is a tier on both hulls and gear. Region danger uses the same ladder, so "bigger ships" and "deeper water" are the same scale.

### Starter hulls

Five, picked at the start. One admiral sails one of them first. The others can be bought or unlocked later. This list is the proposed five:

| Hull | How it fights | Why you'd pick it |
| --- | --- | --- |
| Cutter | One slow cannon in the bow. You aim the whole boat. | Simple, and the obvious first combat hull. |
| Ballista skiff | Broadsides only, ballista-type weapons. You have to circle. | Strong on the crossing pass, helpless if you sail straight at them. |
| Oared galley | Ram and board. Oars, so wind does not move it. | Closes and takes ships. Weak at range. |
| Harpooner | Snags a target, then slows and drags it. | Controls a bigger ship long enough to punish it. |
| Fast sloop | Weak guns, large hold. | The trader. Avoids fights, reaches a rich port, hauls the loot home. |

### Crew

Crew are not a buff icon. Each person is doing a job: a weapon, the sails, or repairs. The admiral is one of the berths, not a separate superpower.

- A mount with nobody on it does not fire.
- Losses in a fight are immediate. A dead gunner is a silent gun until you hire or heal in port.
- Ports are where you hire, heal, and pick up traits. Traits are small and specific (faster reload on ballistae, steadier in a ram), not a generic damage multiplier.

The smallest hulls have the admiral and 3 or 4 crew. That is the whole budget. Specializing means leaving something unmanned.

### Risk, reward, and the sea

- Cargo and salvage stay in the hold until you dock. Dying on the way home is the interesting loss.
- Danger rises in rings out from home water. Same-class prey is the safe grind. Bigger ships and the ports that sell above-class gear are farther out.
- Shallows and reefs are real. A large hull cannot follow a small one through them. That is the small ship's edge, not a damage bonus.
- The map is procedural. A port you discovered should still be there later. See open questions on seeds.

### Other systems worth building toward

- **Boarding and capture.** A damaged ship can be taken. That is a second way to get a bigger hull, besides buying one.
- **Wind.** Sails care about the wind. Oars do not. The galley ignores a headwind. The sloop lives by it.
- **Ammo.** Not every shot is the same ball. Chain shot for sails, grapeshot for crew. Stock is cargo, bought in port, not a timed power-up.
- **Eras by distance.** Near home: ballistae and light guns. Farther out: cannon, then heavy guns. The water you are in tells you the technology.
- **Ports are not identical.** Each has a specialty, its own prices, and contracts or bounties. A port deep in danger stocks the gear that can punch above class.

### Suggested build order

Visual work runs alongside all of this. It does not wait for a finished art direction, and it does not replace these steps.

1. Ship and gear data: mounts, firing arcs, and three of the starter hulls actually playable.
2. Salvage drops, and one port with a refit screen.
3. A procedural sea with danger zones and more than one port.
4. Crew jobs, boarding, wind, and ammo types.

## Graphics

Not decided. The early particle-effect ideas (wake, shot trails, impacts, explosions, foam) are the direction the owner liked. The effects in the current build are being judged now. Do not lock a style, a palette, or a "final" look in this document until that judgment is in.

Whatever the look becomes, it has to stay readable: which way the ship is pointing, which mounts are firing, what the wind is doing, and how large the other hull is. Class and arc matter more than spectacle.

## How the current build maps

The playable game is one arena fight. It is useful as combat feel and as a place to judge effects. It is not the admiral loop.

| This design | In the build today |
| --- | --- |
| Choose a starter hull | One player boat. No choice. |
| Mounts and firing arcs | One bow gun. The whole boat aims it. |
| Crew of admiral + 3–4 | No crew. |
| Hold, salvage, dock, refit | No cargo and no ports. A kill adds score. |
| Gear drops and class locks | No gear. Pickups are repair, rapid fire, and spread shot for a few seconds. |
| Danger rings and a procedural sea | A fixed bay, 5200 by 3400, and waves of chasers, tanks, gunners, and a boss. |
| Sinking modes | The round ends. Best score is saved. You sail again on the same terms. |
| Wind, ammo, boarding | Not present. Enemies bump the hull; the bump is a short nudge, not a capture. |

The wave enemies and the timed pickups are the prototype's stand-in for "harder ships" and "getting stronger." Both cut against the pillars. New work should replace them with hulls, gear, and ports, not add more pickup types.

What is worth keeping as feel, until the owner says otherwise: top-down steering, a boat that coasts, weapons that care which way the hull points, and the particle work around wakes, shots, splashes, and sinking.

## Data, so content can grow

Ships, gear, and ports should be Godot `Resource` files, not stats buried in scripts. Adding a hull or a port should be a new file, not a code change.

Keep the **template** separate from the **ship you are sailing**.

- `ShipHull` is the catalog entry: id, name, class, tonnage budget, crew berths, hold size, speed and turn, whether it uses sails, oars, or both, and its mounts.
- `Mount` is an arc (bow, port, starboard, stern), a size, and where it sits on the hull.
- `Gear` is the catalog entry: id, class, weight, crew required, mount size, and a fit rule of hard lock or penalty. Weapons name the arcs they can sit on, their reload, and which ammo they take. Penalties are data (turn, reload, crew tied up), not a special case in combat code.
- `Port` is id, danger ring, specialty, stock, price shifts, and the contracts it offers.
- The sailed ship is a small save object: which hull, what is mounted, who is crewing it, what is in the hold. That object is not the catalog resource. It is the admiral's current build.
- `AdmiralSave` lives under `user://`: name, the sinking mode, banked gold, unlocks, and the sailed ship. Catalog resources stay in the project. The save points at them by id.

A sensible layout:

```
data/hulls/cutter.tres
data/gear/light_bow_cannon.tres
data/ports/home.tres
data/ammo/chain_shot.tres
```

Combat code should ask the sailed ship "what is on the bow mount, and is it crewed?" rather than branching on the hull's name. That is what lets a cutter and a later frigate share one weapons pass.

## Decisions already made

- Sinking is a mode chosen for the admiral: lose ship and cargo but keep gold and unlocks; lose only the hold; or permadeath.
- Over-class gear is per item. Some pieces are hard-locked by ship class. Some mount with penalties.
- Progression is structure and choice, not timed power-ups.
- Graphics direction is explicitly not chosen yet.

## Open questions

For the owner. None of these are decided by this document.

1. In the ship-loss mode, does fitted gear go down with the hull, or only loose cargo in the hold?
2. In the cargo-only mode, do crew survive, and do you keep a captured hull you were sailing?
3. Does permadeath wipe every unlock, or is there a thin codex that outlives the admiral?
4. Are the five starter hulls above the right five, and are three of them enough for the first playable choice?
5. Is class a single ladder shared by hulls, gear, and map rings, or do those tiers differ?
6. Which early weapons are hard-locked, and which take a penalty? A heavy gun on a cutter is the case to decide first.
7. Do the current arcade pickups disappear entirely, or does something like bought repair supplies and ammo remain as cargo?
8. Should the eventual ship still steer like today's boat (coast, turn the hull to aim), or does sailing change once wind and oars exist?
9. Is boarding required before the first port, or is it step 4 of the roadmap as proposed?
10. One admiral save, or several slots? Does a procedural map keep its seed so ports stay put?
11. Graphics: stay top-down 2D, and which of the current effects stay after they are judged?

## Roadmap

Same order as the proposed build steps above. Step 1 is the first thing that makes this document true in the game: mounts, arcs, and more than one hull. Until that exists, the prototype remains a prototype.
