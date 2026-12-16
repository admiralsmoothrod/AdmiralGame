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
5. **The sea behaves like a sea.** Wind, momentum, and a real turning radius. Oars are the exception, not a shortcut around sailing.

## The admiral's loop

1. Create an admiral in one of several save slots, and choose how sinking works.
2. Choose one of five starter hulls. Each hull fights differently. You can refit that starter; you do not have to capture a ship before the first port.
3. Sail a procedural sea. Fight ships near your class, or push outward.
4. Salvage goes into the **hold**. It is not banked until you dock. Gear dropped by a wreck sits in the hold until port. Ammo and repair supplies are the exception: they can be used as soon as they drop.
5. At a port, sell loot, buy gear, refit mounts on the ship you have (including a starter), change hulls, hire or heal crew, and take contracts.
6. Repeat, farther from home, against larger ships, toward ports with better stock.

Gold you have already banked is not the same thing as cargo still in the hold. That split is what makes the trip back to port the risky part, on every mode except the easiest.

## Sinking

Chosen when starting a new admiral. Four modes, easiest first.

| Mode | What you lose | What you keep |
| --- | --- | --- |
| Story (easiest) | Nothing. You respawn and continue. | Ship, fitted gear, hold, gold, unlocks, crew |
| Easy | The cargo in the hold | The sailed hull (including one you captured), fitted gear, crew, gold, unlocks |
| Normal | The hull you were sailing, everything fitted on it, and the hold | Gold already banked, and unlocks |
| Permadeath | The admiral. Full restart. | Nothing of that admiral. No codex, no unlocks, no gold. |

Normal is the mode that "has to hurt a bit." Fitted gear goes down with the ship. A toggle on that mode lets a player keep fitted gear and lose only the hull and the hold. The toggle defaults to **on** (fitted gear is lost). It is tunable if that default feels too harsh or too soft. The toggle does not exist on the other three modes.

Easy means only the hold. Crew were not named separately; they stay, because the loss is cargo and nothing else.

On Story mode you respawn at the nearest port that is largely compatible with the ship you are sailing, and only among ports you have already visited. Largely compatible means the port's danger ring is the same class as the hull, or one class lower. A visited port in a higher ring does not qualify. If none of the visited ports qualify, you respawn at the home port. Home is always visited.

## Gear and class

Gear that hits above a ship's class is a mix, **per item**, not one global rule.

- **Hard lock.** The item cannot be mounted on a ship below its class. The port can still sell it. You need a bigger hull.
- **Penalty fit.** The item mounts, and the ship pays for it: slower turning, a longer reload, or a crew berth tied up. The penalty is part of the item, not a special case in combat code.

No item is both a free upgrade and an over-class gamble. If it fits a lesser ship with no downside, it is not over-class.

**Recommendation, tunable.** One class step up, or the right kind of weapon that is simply heavy for the hull, is a penalty fit. Two or more classes up is a hard lock. A heavy gun does not mount on a cutter. A larger ballista, or a bow gun one step heavy for the cutter, mounts and makes the boat slower to turn or slower to reload. Same-class gear fits clean. If play shows that rule is too tight or too generous, change the step, not the two categories.

**Recommendation, tunable.** Hulls, gear, and map rings share **one** class ladder, so "a class 2 ship in class 2 water" is one idea, not three numbering systems. The ladder is not a pile of systems on day one. A new admiral gets a working default fit and can sail. Specialization (which mount is crewed, which ammo is in the gun, whether to force an over-class fit) is there when you open the refit screen, not dumped on the first fight. If that still feels flat, add a choice. If it feels like a spreadsheet, hide the optional layer until the first port.

## Ships

A hull has:

- **Mounts**, each with a firing arc: bow, port broadside, starboard broadside, or stern. A bow cannon means you aim the ship. A broadside means you sail across the target.
- A **tonnage** budget. Guns, sails, and stores have weight. Over the budget and the hull will not take the fit.
- **Crew capacity.** The admiral plus 3 or 4 crew on the smallest ships. More crew on larger hulls.
- A **cargo hold**, separate from fitted gear. Trade goods and most salvage live here until you dock.

A piece of gear is compatible when its mount size fits, its weight fits the budget, and it has the crew it needs. Starter hulls use the same rules. You can change their guns, ammo, and stores at port without capturing anyone first.

### The five starter hulls

These five are the set. A new admiral picks one. The others can be bought or unlocked later, in another slot or the same career.

| Hull | How it fights | Why you'd pick it |
| --- | --- | --- |
| Cutter | One slow cannon in the bow. You aim the whole boat. | Simple, and the obvious first combat hull. |
| Ballista skiff | Broadsides only, ballista-type weapons. You have to circle. | Strong on the crossing pass, helpless if you sail straight at them. |
| Oared galley | Ram and board. Oars, so wind does not move it. | Closes and takes ships. Weak at range. |
| Harpooner | Snags a target, then slows and drags it. | Controls a bigger ship long enough to punish it. |
| Fast sloop | Weak guns, large hold. | The trader. Avoids fights, reaches a rich port, hauls the loot home. |

"Several slots" in the owner's answer is read as several **save** slots: separate careers, so one admiral is not forced to be every playstyle. Recommend four. The count is tunable. Whether those words also meant gear or mount slots on a hull is still open. See open questions.

## Sailing

Sailing mimics real life more than the current arcade boat. This replaces "coast a little, spin to aim" as the target feel.

- **Wind** has a direction on the water. Sailing hulls care about it. Oars do not. The galley ignores a headwind. The sloop lives by it.
- **Points of sail.** Close-hauled, beam reach, broad reach, and a run. A sailing hull has a no-go arc into the wind, about 45 degrees either side. Inside that arc it makes no headway until it tacks. The angle is tunable.
- **Momentum.** Speed carries. Releasing the helm does not stop the ship. Stopping takes time, and more time when you are heavy or fast.
- **Turning radius.** You do not spin in place under sail. The turn is tighter when you are slow and wider when you are fast. Oared hulls turn tighter and can back down.

Aiming a bow gun still means aiming the hull. On a sailing ship that is a real maneuver, not a pivot.

## Dispositions

Ships on the water are not a wave. Most of them are about their own work: a patrol, a short route, or a loiter, sailed on the same wind as the player. You choose the fight. The bay keeps about six sails and replaces one every 12 seconds. A flagship is uncommon and territorial.

A ship becomes hostile in three ways.

- You fire on it or hit it. Ships of the same faction within 200px join. Out to 620px they might, and the chance falls off with distance.
- You crowd it while looking dangerous. The threat radius starts at 260px, grows if you are stronger or your bow points at them, and stays between 120 and 480. They go wary first (sheer off, a gold mark) and attack if you stay on them for 2.5 seconds. A flagship's own water is 460px, and that wait is shorter.
- It is short of supplies (below 0.35) and you look easy: hull under half, a lower class, or two fewer crew berths. Every 5 seconds it rolls a 10% chance to come raiding.

Hostile ships break off when their hull is under 28%, when you clearly outmatch a ship that is already hurt, or when they cannot find you for 8 seconds past 1050px. They flee, then settle back to calm after about 6 seconds clear.

Marks above a ship: dim for calm, gold for wary, red for hostile, pale blue for fleeing. The HUD names a ship when it turns on you. The numbers live in `scripts/disposition.gd`.

## Crew, boarding, and the map

These are still proposals. The owner has not signed off on the details. They are here so the roadmap has somewhere to go.

Crew are not a buff icon. Each person is doing a job: a weapon, the sails, or repairs. The admiral is one of the berths. A mount with nobody on it does not fire. Ports are where you hire, heal, and pick up narrow traits. That system waits until the hulls and the first port exist. It should show up as an optional layer, not the first screen.

What a loss means in a fight is a toggle, chosen with the admiral and tunable later.

- **Knocked out.** A downed crew member is out for the rest of the fight. After you disengage, and a further short wait with no enemy on you, they come to. Recommend about a minute clear of combat. The wait is tunable.
- **Dead until replaced.** They stay dead until you hire someone in port.

Story and Easy default to knocked out. Normal and Permadeath default to dead until replaced. The player can switch the toggle on any mode.

Boarding and capture are a later way to take a damaged hull. They are not required before the first port, and they are not required to modify a starter.

- Cargo and most salvage stay in the hold until you dock. Ammo and repair supplies do not: they drop from fights and can be used immediately. Rapid-fire and spread-shot style power-ups do not belong in the game.
- Danger rises in rings out from home water. Same-class prey is the safer grind. Bigger ships and the ports that sell above-class gear are farther out.
- Shallows and reefs are proposed as the small ship's edge: a large hull cannot follow through them.
- The map is procedural. Each save slot has its own seed, so each career has its own sea. Ports you found in that slot stay where they were. Another slot is a different ocean.
- Near home: ballistae and light guns. Farther out: cannon, then heavy guns. Proposed, not scheduled ahead of the first port.
- Ports are not identical. Each would have a specialty, its own prices, and contracts or bounties.

## Graphics

The game stays top-down. The art needs a rework toward something more realistic. That rework is planned, not done. The current particle set is a stand-in while that work happens.

Direction for the rework:

- **Water.** A sea surface read from above: swell, wind streaks, and foam that belongs to the hull's speed, not a flat color with sparks on it. Shallows should look shallower.
- **Hulls.** Wooden ships seen from above, with deck, masts, and guns you can tell apart. Class should read as size and shape, not as a tint.
- **Wakes.** A wake that matches speed and turn, longer and wider on a heavier hull, thin on a cutter.
- **Light.** Sun on water and on deck, still from above. No switch to a 3D camera. Time of day can wait.
- **Weapons and hits.** Muzzle smoke, spray, and a sinking hull should read as powder, water, and wood. They should not read as arcade pickups.

Readability still wins: which way the bow points, which mount fired, where the wind is, how large the other ship is.

## How the current build maps

The playable game is one arena fight. It is useful as a place to judge effects. It is not the admiral loop, and its handling is not the target sailing model.

| This design | In the build today |
| --- | --- |
| Five starter hulls, several save slots | One player boat. No choice and no slots. |
| Mounts and firing arcs; starters can be refit | One bow gun. The whole boat aims it. Nothing to refit. |
| Crew of admiral + 3–4 | No crew. |
| Hold, salvage, dock, refit | No cargo and no ports. A kill adds score. |
| Ammo and repairs now; no arcade power-ups | Pickups are repair, rapid fire, and spread shot for a few seconds. Repair is the only one that stays in spirit. |
| One class ladder, danger rings, a procedural sea | A fixed bay, 5200 by 3400, and waves of chasers, tanks, gunners, and a boss. |
| Four sinking modes | The round ends. Best score is saved. You sail again on the same terms. |
| Wind, points of sail, momentum, turning radius | The boat coasts and turns at a fixed rate. No wind. |
| Realistic top-down rework | Top-down already. Water, hulls, wakes, and hits are still the prototype look. |

Do not add more timed combat pickups. Replace rapid fire and spread shot when the gear and ammo model exists. Keep repair supplies as the ancestor of the repair items that drop and apply immediately.

## Data, so content can grow

Ships, gear, and ports should be Godot `Resource` files, not stats buried in scripts. Adding a hull or a port should be a new file, not a code change.

Keep the **template** separate from the **ship you are sailing**.

- `ShipHull` is the catalog entry: id, name, class, tonnage budget, crew berths, hold size, sail or oar or both, speed and turn, and its mounts.
- `Mount` is an arc (bow, port, starboard, stern), a size, and where it sits on the hull.
- `Gear` is the catalog entry: id, class, weight, crew required, mount size, and a fit rule of hard lock or penalty. Weapons name the arcs they can sit on, their reload, and which ammo they take. Penalties are data (turn, reload, crew tied up).
- `Ammo` and repair supplies are items you can hold and use without a port.
- `Port` is id, danger ring, specialty, stock, price shifts, and the contracts it offers.
- The sailed ship is a small save object: which hull, what is mounted, who is crewing it, what is in the hold. That object is not the catalog resource.
- Each save slot is an `AdmiralSave` under `user://`: name, sinking mode, whether normal mode's fitted-gear toggle is on, banked gold, unlocks, and the sailed ship. Catalog resources stay in the project. The save points at them by id.

A sensible layout:

```
data/hulls/cutter.tres
data/gear/light_bow_cannon.tres
data/ports/home.tres
data/ammo/chain_shot.tres
```

Combat code should ask the sailed ship "what is on the bow mount, is it crewed, and what is loaded?" rather than branching on the hull's name.

## Decisions already made

- Four sinking modes: Story (respawn, lose nothing), Easy (hold only), Normal (ship, fitted gear, and hold; gold and unlocks stay, with fitted-gear loss as a toggle that defaults on), Permadeath (full restart, nothing carries).
- Story respawn is the nearest already-visited port whose danger ring matches the ship's class or is one class lower. If none qualify, the home port.
- Each save slot has its own procedural map and seed.
- Crew loss is a toggle. Knocked out (recover after you disengage, plus a short clear wait) is the default on Story and Easy. Dead until you hire a replacement is the default on Normal and Permadeath. Both the toggle and the wait are tunable.
- Over-class gear is per item: hard lock or penalty fit. Recommended split: one class up can penalty-fit, two or more is locked. Tunable.
- One shared class ladder, with specialization available but not required up front. Tunable.
- The five starter hulls above are the set, and they can be refit without boarding first.
- Several save slots, so different playstyles are different careers. Recommend four.
- Ammo and repair supplies drop and can be used immediately. Other arcade power-ups (rapid fire, spread shot) go.
- Sailing is realistic: wind, points of sail, momentum, turning radius. Oars ignore wind.
- Boarding is not required before the first port.
- Graphics stay top-down and get a realistic rework (water, hulls, wakes, light). Not done yet.
- Progression is structure and choice, not timed power-ups.

## Open questions

The three questions that were here are decided: Story respawn, one map seed per save slot, and crew loss as a mode-default toggle.

1. "Several slots" was read as several admiral save slots. Did that also mean gear or mount slots on a ship?

## Roadmap

Visual work runs alongside these steps. The realistic top-down rework does not block them, and it does not replace them.

1. Ship and gear data: mounts, firing arcs, the five starter hulls as data, and a refit that can change a starter's fit. Several admiral save slots, including the sinking mode.
2. Salvage drops (gear into the hold; ammo and repairs usable immediately), and one port with that refit screen.
3. A procedural sea with danger zones, wind, and more than one port.
4. Crew jobs, boarding, points of sail in full, and ammo types beyond the first repair-and-ball loadout.

Step 1 is the first thing that makes this document true in the game. Until those hulls exist, the prototype remains a prototype.
