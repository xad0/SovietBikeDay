# Starter vehicle roster

This pack contains the ten starter-roster models plus a refined staged Delta default. Each vehicle has an editable component-level `.blend` source and an optimized `.fbx` export under its own folder. The inspected legacy `Moped_Delta/` source and its component exports remain unchanged; the refined default is staged under `Moped_Delta_Refined/` for mechanics integration.

## Build and export

Use Blender 5.2 or newer and run from the repository root:

```powershell
blender --background --python assets/Vehicles/Scripts/build_starter_roster.py
```

To rebuild selected models, append their folder names after `--`, for example:

```powershell
blender --background --python assets/Vehicles/Scripts/build_starter_roster.py -- Ring_R13 Javo_350Type634
```

The generator writes `<Folder>/<Folder>.blend` and `<Folder>/<Folder>.fbx`. It also writes `starter_roster_manifest.json` with measured source bounds, the FBX conversion scale, mesh/face counts, and assembly names. Blender source geometry uses approximate meter dimensions; FBX export scales by `3.5714286` so the intended Roblox bounds are in studs. Forward is `+Z` in the source and up is `+Y`. FBX export uses `-Z` forward and `+Y` up, with transformed geometry baked into the export.

## Roblox Studio import

1. In Studio, open **3D Importer** and choose the `.fbx` for the desired roster model.
2. Keep imported scale at `1.0`; the FBX already contains the meter-to-stud conversion.
3. Confirm the preview is upright, with the front wheel toward the model's `+Z` direction. The FBX round-trip validator checks the imported width, height, and length in studs.
4. Import materials. Each assembly carries named, embedded PBR material color/metallic/roughness values. No external image textures are required or referenced.
5. Preserve the named major assemblies (`FrontWheel`, `RearWheel`, `SteeringAssembly`, `PowertrainVisual`, `FuelTank`, `SeatAndSideCovers`, `FendersAndLuggage`, `MainFrameAndBody`; sidecar models also include `SidecarBody` and `SidecarWheel`) when assembling the imported model. The source `.blend` retains the full detailed meshes; the FBX combines static detail by assembly to keep Roblox instance count low. Wheel and steering assemblies have axis pivots.

The FBX models are visual assets. They do not include vehicle constraints, scripts, collision tuning, rigging, animation, or runtime physics. Add those separately when integrating a model into gameplay. The `.blend` sources can be adjusted and re-exported using the generator.

## Roster and visual distinctions

| Reference | In-game model | Main visual cue |
|---|---|---|
| Riga-13 | Ring R-13 | Compact red step-through frame, small wire wheels, rack and high-set lights |
| Verkhovyna-6 | Vierh V-6 | Pressed-steel step frame, square lamp, pedal cranks |
| Karpaty-2 | Karp K-2 | Longer tank, yellow accents, high exhaust and perforated heat shield |
| Minsk MMVZ-3.112 | Misk M-112 | Blue light commuter, teardrop tank, rear rack and twin shocks |
| Voskhod-3M | Kolhoz K-3M | Yellow 175-class standard, round lamp and blue side covers |
| IZH Planeta-3.02 | Pish Planeta-3.02 | Blue single-cylinder standard with angular tank and side badges |
| IZH Jupiter-3.02 | Pish Jupiter-3.02 | Blue transverse twin with paired exhausts and angular tank |
| Jawa 350 Type 634 | Javo 350 Type 634 | Deep red twin, bright trim, chrome fenders and enclosed chain guard |
| Ural M-67-36 | Yar Y-67/36 | Green boxer twin with open utility sidecar |
| Dnepr MT-16 | Dipper D-16 | Olive boxer twin, driven sidecar wheel and shaft detail |

The staged Delta default is `Moped_Delta_Refined/` (`Delta RMR 24`), a 50 cc-style moped with a long tank and saddle, chain guard, luggage rack, spoke wheels, rear shocks, and an air-cooled single-cylinder visual engine. Its FBX assembly names use `Moped_Delta_Refined_` prefixes with `FrontWheel`, `RearWheel`, `MainFrameAndBody`, `SteeringAssembly`, `PowertrainVisual`, `FuelTank`, `SeatAndSideCovers`, and `FendersAndLuggage` suffixes. Wheel and steering assemblies retain pivots at their physical axes.

## Validation

`assets/Vehicles/Scripts/validate_starter_roster.py` re-imports each FBX into Blender, checks mesh count, material assignments, polygon budget, nonzero bounds, and expected Roblox-stud dimensions from the manifest. `render_roster_preview.py` makes neutral side, front-three-quarter, or rear-three-quarter PNG previews for visual inspection.
