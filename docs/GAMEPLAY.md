# Gameplay notes

## Starting a bike
- Walk up to your bike and hold `F` to mount it (it has its own key and is always shown, so a nearby shop or pump prompt cannot hide it).
1. `I` ignition on. Nothing works without it.
2. `T` open the fuel tap. A shut tap means the engine cranks but never fires; shutting it while running starves the engine after about 8 seconds.
3. `C` pull the choke when the engine is cold (below about 45 C). Out on a warm engine it floods; left out while riding it runs rich and loses power.
4. Neutral, or clutch in (`Shift`) for geared bikes, then `F` to kick the kickstarter (it takes longer when the engine is cold). Most mopeds have a centrifugal clutch and need no lever. The Ring R-13 and R-22 have a multi-plate clutch with a lever (`Shift`), like the real Riga mopeds, so treat them like a small geared bike.

Ignition and choke reset when you get off; the fuel tap stays as you left it.

The key, fuel tap, choke knob and kick lever are real parts on the bike. They move when used, and the owner can click them from beside the bike.

## Parts
Parts are bought in the parts shop by name, each with a preview, and fitted at the workbench. Each size shows on the bike: the cylinder kit goes 70, 90, 110 cc (with the size stamped on the head), and the carburettor, exhaust, sprocket, brakes, shocks and tyres each have three sizes too.

## Stalling
- Stopping in gear without the clutch, or braking in gear with the clutch out, wears the engine (a stall costs 4 health; braking wears it steadily, worse at low revs). Pull the clutch (`Shift`) first.
- Stopping in gear with the clutch out kills a manual engine.
- A wheelie gauge on the left of the screen shows the nose angle: keep the marker in the green band, ease off in amber, and you are past the point of no return in red.
- Militsiya patrol cars (canary yellow, blue stripe, an officer beside each) stand along five roads. Do a wheelie within sight of one for over a second and its beacons flash and it chases you at 85 km/h. If it stays on your tail you are pulled over and fined (25 rubles, plus 15 for each earlier offence, up to 120). If you outrun it you are not stopped, but it takes your plate and the fine for fleeing is double. It cannot take more than you have, and a quiet five minutes clears your record.
- `L` takes the number plate off or puts it back (only while stopped, and the plate really disappears from the bike). With no plate the patrol cannot read it when you outrun them, so fleeing is free, but a patrol that sees a plate-less bike within 70 studs gives chase anyway, and being caught costs half as much again plus a flat 40 rubles for the missing plate. A flashing "MILITSIYA PURSUIT" banner shows while a car is after you.
- Ambient traffic: Zhiguli-style cars, lorries and villagers on mopeds drive back and forth along the longer roads in the right-hand lane (11 to 16 vehicles, see `Traffic.luau`). They are scenery: you can ride through them, and they do not react to you.
- The southern highway (R16, along the bottom edge of the map): a 44-stud dual carriageway with two lanes each way, a concrete median, guard rails, street lamps and green gantry signs. It runs from the west edge to the end of the regional road in the south-east, and a slip road (R17) from the end of the northern forest lane joins it at the middle. The fast traffic uses it.
- Going too far back on a wheelie drops the bike but does not kill the engine.
- Wheelies are exempt: dabbing the rear brake to lower the nose does not stall or wear the engine, and a scrape or hard landing on one wheel is not counted as a crash unless it is a real wall.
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

## Day and night
A full day lasts 24 minutes of real time, starting at the overcast morning. Light, fog and ambient colour follow the sun with a warm dusk and dawn and a dark blue night. Headlights come on with the engine.

## The bike market
- New players start with 300 rubles and no bike. Buy one in the garage menu (M).
- The market lot is down the road from spawn; walk up to the booth and press the prompt. The BUY tab has a seller list on the left (players and local sellers) and their bikes on the right.
- The BUY tab can be filtered by model, minimum condition and maximum price, and sorted by price. Ten local sellers are always there. When one sells a bike, another turns up after a minute or two.
- The sell spot is further along the road. The SELL tab lets you sell a bike to the dealer for a fixed offer, or list it for other players at your own price (up to 12 listings).
- A listed bike cannot be ridden until it sells or you take it off the market. Listings vanish when you leave the server.
- The market is a turgus: stalls with striped awnings, named vendors and shoppers who breathe and glance around (animated on your screen only).

## Loading
A loading screen with tips covers the game until the world is built, your character has spawned and the ground around you has streamed in. It gives up waiting after 60 seconds.

## If something breaks
Extras (market, fitted-part models, bike switches, day cycle, weather, sounds, settings, villagers) start in protected calls. If one fails, the rest of the game still runs and the Output window shows a warning that names it.

## High-resolution trees
Trees beside the roads are real meshes built at start-up (bumpy bark, root flare, tapering branches, lumpy foliage, drooping spruce tiers). This needs **Allow Mesh / Image APIs** switched on: in Studio under Game Settings > Security, and for a published game in the Creator Dashboard under Settings. If it is off, the Output window says so and the parts-built trees are used instead.

## Roads: branches, worn roads and dirt tracks
- About 30 branch roads (B1, B2, ...) now leave the main roads: side streets, old farm roads and dirt tracks, with a few short footpath tracks off the branches. They are generated with a fixed seed when the game starts, so everyone gets the same roads, and they keep clear of other roads and of houses. Roads leaving the highway are 12 studs wide.
- Main roads are wider: the regional road R1 is 30 studs, the village road R2 20 and R11 16.
- Worn asphalt (R3, R12 and some branches) has potholes, patches and faded lines. Dirt tracks (R6, R9, R15 and many branches) have wheel ruts and puddles and no lines. Both show on the minimap, and dirt tracks use the gravel colour.
- The generated side streets have houses along them (more on tarmac streets than dirt tracks). Up to 10 of the tarmac side streets end in a neighbourhood: a link road to a cobbled turning circle with a green, a well, two benches and a lamp, ringed by 4 to 7 houses that face the middle.
- House types: timber farmhouse, brick house, cottage, two-storey town house, dacha with a glazed veranda, brick house with a garage, and an L-shaped house with a cross-gable wing. They are mixed by number, so neighbours differ. Up to four estates (a pair of five-storey panel blocks with balconies and stairwell entrances) stand well back from the main roads.
- Barracks: up to three yards, each with two long plank barracks (four rooms apiece, each with its own door, chimney and aerial, and outhouses behind) round a well. Flat complexes: up to two very long five-storey panel walls of flats (18 bays, eight stairwells) with birches and benches in the courtyard in front.
- Sharper textures: the server adds a MaterialVariant for each common material with a smaller texture tile, so brick, concrete, wood, asphalt and ground repeat their detail more often. Each client turns them on at start-up and can switch back to the default in the settings menu (TEXTURES button).

## Fuel tap reserve
- The fuel tap has a reserve position, like a real Soviet bike. When the main tank runs dry the engine sputters for about five seconds and then dies unless you turn the tap to reserve (R, or click the lever). Kicking it again with only reserve fuel left will not start it until the tap is on reserve. The HUD shows FUEL OPEN or FUEL RES, and the lever on the bike turns to match. Turn it back to main after refuelling.
- The lean now follows the steering through two quick filters, so it begins at once but builds up and settles smoothly.
