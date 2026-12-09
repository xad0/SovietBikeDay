# Gameplay notes

## Starting a bike
1. `I` ignition on. Nothing works without it.
2. `T` open the fuel tap. A shut tap means the engine cranks but never fires; shutting it while running starves the engine after about 8 seconds.
3. `C` pull the choke when the engine is cold (below about 45 C). Out on a warm engine it floods; left out while riding it runs rich and loses power.
4. Neutral, or clutch in (`Shift`) for geared bikes, then `F` to crank. Mopeds have a centrifugal clutch and need no lever.

Ignition and choke reset when you get off; the fuel tap stays as you left it.

## Stalling
- Stopping in gear with the clutch out kills a manual engine.
- Hitting something at speed kills the engine if it was connected to the wheel (or the hit is hard), and wears engine health. A violent hit throws the rider off.

## Parts
1. Buy a part at the spare parts shop. It goes into your bag.
2. Spawn your bike, ride it into the garage, get off, switch the engine off and use the bike lift (hold `R`).
3. Use the workbench (`E`) to fit the parts. The server only accepts a fit while your bike is on the lift and you are at the workbench.

## Sound
All audio lives in `src/shared/Audio/SoundBank.luau` (free Roblox library sounds) and plays from `src/client/Controllers/Sounds.luau`.
- Every bike in range has an engine loop pitched by its real RPM, with a starter chug, a wind-down when it stalls, rev limiter cut-outs and a rough run when the engine is worn.
- Gear changes, ignition / fuel tap / choke clicks, crashes and jump landings, the workbench, the bike lift, the parts shop and purchases all have sounds, and countryside birds play quietly in the background.
- A sound that fails to load is named in the Output window (`[Sounds] ... did not load`); change its id in `SoundBank.luau`.
