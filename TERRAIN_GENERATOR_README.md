# Rogue Lineage Terrain Generator

A professional, high-performance 3D Perlin Noise terrain generation system for Roblox Studio featuring extreme verticality, overhangs, caves, and environmental storytelling through procedural geometry.

## Features

### Advanced Noise Architecture
- **Layered Fractal Noise**: Multiple octaves combine to create realistic, detailed terrain
- **3D Density System**: True 3D noise enables overhangs, caves, floating islands, and arches
- **Plateau Masking**: Secondary noise layer creates inhabitable flat areas amidst vertical cliffs
- **Valley Carving**: Exponential noise shaping creates deep, dramatic ravines

### Intelligent Biome System
Materials are assigned based on:
- **Height**: Snow at peaks, grass at mid-elevation, mud in valleys
- **Slope**: Rock/Basalt on steep cliffs, organic materials on flat areas
- **Randomization**: Natural variation within biome zones

### Performance Optimized
- **Chunk-Based Generation**: Processes terrain in manageable segments
- **Automatic Yielding**: Prevents Studio from freezing during generation
- **Efficient Voxel Writing**: Uses `WriteVoxels` for optimal performance
- **Progress Reporting**: Real-time feedback with ETA estimates

## Installation & Usage

### Method 1: Run in Command Bar (Quick Test)
1. Open Roblox Studio
2. Open your place/game
3. Copy the entire contents of `RogueTerrainGenerator.lua`
4. Open the Command Bar (View → Command Bar)
5. Paste and press Enter

### Method 2: Script Object (Recommended)
1. In Roblox Studio, go to ServerScriptService
2. Insert a new Script (Insert → Object → Script)
3. Name it "TerrainGenerator"
4. Paste the contents of `RogueTerrainGenerator.lua`
5. Run the game (F5) or use "Run" button

### Method 3: Plugin (For Repeated Use)
1. Save the script as a Roblox Plugin for easy access
2. Place in your Plugins folder
3. Access from the Plugins tab in Studio

## Configuration

All settings are in the `Settings` table at the top of the script:

### Map Configuration
```lua
MapSize = Vector3.new(512, 256, 512)  -- Total terrain dimensions
ChunkSize = 16                        -- Generation chunk size
Resolution = 4                        -- Voxel resolution (4 = 4 studs per voxel)
Seed = 12345                         -- Random seed (change for different maps)
```

### Noise Parameters

**Base Noise** (Large mountain shapes):
```lua
Frequency = 0.005    -- Lower = larger features
Amplitude = 120      -- Higher = more extreme verticality
Octaves = 3          -- Number of noise layers
```

**Detail Noise** (Surface ruggedness):
```lua
Frequency = 0.025    -- Higher = finer details
Amplitude = 15       -- Lower = subtle variations
```

**Plateau Mask** (Flat inhabitable areas):
```lua
Threshold = 0.3           -- Higher = fewer plateaus
FlattenStrength = 0.7     -- How much to flatten (0-1)
```

**Density Noise** (Overhangs/Caves):
```lua
Threshold = 0.35          -- Higher = more solid terrain
CaveIntensity = 0.15      -- Higher = more caves
OverhangBias = 0.1        -- Vertical bias for overhang formation
```

### Performance Tuning

**For Faster Generation** (less detail):
- Increase `Resolution` to 8 or 16
- Decrease `Octaves` to 2
- Increase `ChunkSize` to 32

**For Higher Quality** (more detail):
- Decrease `Resolution` to 2 or 1
- Increase `Octaves` to 4 or 5
- Decrease `ChunkSize` to 8

**Warning**: Lower resolution = longer generation time!

## Customization Guide

### Creating Different Landscapes

**Mountain Range**:
```lua
BaseNoise.Amplitude = 150
ValleyExponent = 2.0
PlateauNoise.Threshold = 0.5  -- Fewer plateaus
```

**Floating Islands**:
```lua
DensityNoise.Threshold = 0.25  -- More air pockets
DensityNoise.OverhangBias = 0.3  -- Stronger overhang bias
BaseHeight = 100  -- Raise everything up
```

**Canyon System**:
```lua
ValleyExponent = 3.5  -- Sharper valleys
BaseNoise.Amplitude = 80
PlateauNoise.FlattenStrength = 0.9  -- Very flat tops
```

**Cave-Heavy Terrain**:
```lua
DensityNoise.CaveIntensity = 0.25
DensityNoise.Threshold = 0.3
```

### Adding New Biomes

Modify the `GetMaterial` function (around line 205):

```lua
-- Example: Add desert biome at low elevation
if y < 30 then
    return Enum.Material.Sand
elseif y < 40 then
    return Enum.Material.Sandstone
end
```

### Changing Material Distribution

Edit the `Biomes` table:
```lua
Biomes = {
    SnowHeight = 140,      -- Adjust snow line
    GrassHeight = 40,      -- Adjust grass starting height
    SteepSlopeAngle = 50,  -- Change what counts as "steep"
    ValleyDepth = 50,      -- Define valley floor
}
```

## Technical Details

### Noise Functions

**FractalNoise**: Combines multiple octaves of Perlin noise
- Each octave adds detail at a different scale
- Lacunarity controls frequency increase per octave
- Persistence controls amplitude decrease per octave

**GetDensity**: 3D noise-based density check
- Returns density value for any point in 3D space
- Enables overhangs, caves, and floating geometry
- Incorporates vertical bias for natural-looking features

**GetTerrainHeight**: 2D heightmap generation
- Combines base + detail noise layers
- Applies valley exponent for dramatic shaping
- Applies plateau mask for flat areas

### Material Assignment Logic

1. **Slope Calculation**: Samples neighboring heights to determine steepness
2. **Height Check**: Determines elevation-based biome
3. **Material Selection**: Combines slope + height with randomization
4. **Priority Order**: Steep slopes override height-based rules

### Performance Characteristics

**Typical Generation Times** (on modern PC):
- 256x128x256 @ Resolution 4: ~15-30 seconds
- 512x256x512 @ Resolution 4: ~60-120 seconds
- 1024x512x1024 @ Resolution 4: ~8-15 minutes

**Memory Usage**: Scales with chunk size, not map size
- ChunkSize 16: Low memory, safe for all systems
- ChunkSize 32: Medium memory, faster generation
- ChunkSize 64+: High memory, risk of crashes

## Troubleshooting

### "Script timeout" error
- Decrease `ChunkSize`
- Decrease `YieldInterval` (yield more frequently)
- Increase `Resolution` (fewer voxels to process)

### Terrain looks too smooth
- Decrease `Resolution` for finer detail
- Increase `DetailNoise.Amplitude`
- Increase `DetailNoise.Frequency`

### Too many overhangs/caves
- Increase `DensityNoise.Threshold`
- Decrease `DensityNoise.CaveIntensity`

### Not enough vertical variation
- Increase `BaseNoise.Amplitude`
- Decrease `ValleyExponent` for gentler slopes
- Increase `ValleyExponent` for sharper valleys

### Generation is too slow
- Increase `Resolution` (8 or 16)
- Decrease `MapSize`
- Increase `ChunkSize`
- Reduce `Octaves`

## Advanced Usage

### Generating Multiple Islands

Modify the `GetTerrainHeight` function to add island masking:

```lua
-- Add after line 161 (after detail layer)
local distanceFromCenter = math.sqrt((x - MapSize.X/2)^2 + (z - MapSize.Z/2)^2)
local islandMask = math.max(0, 1 - distanceFromCenter / (MapSize.X * 0.4))
combinedHeight = combinedHeight * islandMask
```

### Biome Transitions

For smoother material transitions, add noise-based blending in `GetMaterial`:

```lua
local transitionNoise = SeededNoise(x * 0.01, y * 0.01, z * 0.01, Settings.Seed + 3000)
-- Use transitionNoise to blend between materials
```

### Custom Height Functions

Replace the exponent approach with custom curves:

```lua
-- Replace line 166 with:
local customCurve = math.sin(normalizedHeight * math.pi) -- Creates wave-like terrain
combinedHeight = customCurve * (Settings.BaseNoise.Amplitude + Settings.DetailNoise.Amplitude)
```

## Credits

Developed for Roblox Studio terrain generation inspired by Rogue Lineage's dramatic vertical gameplay spaces.

**Algorithm**: Layered Fractal Brownian Motion with 3D density fields
**Noise Function**: Roblox's built-in `math.noise` (Perlin noise implementation)
**Optimization**: Chunk-based region writing with automatic yielding

## License

Free to use and modify for your Roblox projects.
