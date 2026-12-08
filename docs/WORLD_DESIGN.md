# Soviet Bike Day — World Design

## First district: Pamiškė

Status: prototype 0.1.0
Setting: fictional Lithuanian countryside
Visual period: approximately 1990–1998
Map bounds: 2048 x 2048 studs

## Art direction

Late summer, slightly overcast afternoon.
Muted greens, aged cream plaster, faded mint paint,
weathered timber, rusty metal, worn asphalt and pale gravel.

Avoid exaggerated saturation, modern glass buildings,
fantasy scenery and excessive decorative clutter.

## Districts

1. Village centre
   - Soviet apartment block
   - Timber houses
   - Courtyard and bus stop
   - Local streets

2. Garage district
   - Private concrete garages
   - Shared garage yard
   - Repair workshop
   - Vehicle gathering area

3. Main road
   - Rural asphalt
   - Faded centre markings
   - Utility poles
   - Petrol station

4. Countryside
   - Gravel tracks
   - Farmstead and barn
   - Pine and broadleaf woodland
   - Gentle hills

5. Lake
   - Sandy shoreline
   - Wooden pier
   - Woodland surroundings

## Technical rules

- All static environment parts should be anchored.
- Avoid unnecessary dynamic lights.
- Keep decorative foliage non-collidable.
- Keep road and obstacle collision geometry simple.
- Use reusable building and vegetation assets.
- Keep vehicle simulation independent of visual quality.
- Replace primitive structures with original Blender assets
  as the art pipeline develops.

## Expansion

Future areas can add:
- More villages and farms
- Industrial buildings
- Abandoned factory
- Forest roads
- Larger regional road connections
- Additional garage compounds
## Roadside life

`RoadsideLife.luau` scatters small details along every road after the big landmarks are placed:
wayside shrines, kilometre posts, bus shelters, fruit stalls, orchards, allotment gardens,
scrapyards, field fences and firewood sheds. Spots are random but seeded, kept off the roads,
off steep ground and clear of everything already placed.
