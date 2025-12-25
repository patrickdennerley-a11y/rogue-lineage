--[[
	ROGUE LINEAGE INSPIRED TERRAIN GENERATOR

	A professional, optimized 3D Perlin Noise terrain generation system
	for Roblox Studio featuring extreme verticality, overhangs, caves,
	and environmental storytelling through procedural geometry.

	Features:
	- Layered Fractal Noise (Multiple Octaves)
	- 3D Density-Based Generation (Overhangs, Caves, Floating Islands)
	- Intelligent Biome Assignment (Height + Slope Based)
	- Chunk-Based Performance Optimization
	- Reproducible Seed System

	Usage: Run this script in Roblox Studio to generate terrain
]]

-- ============================================================================
-- SETTINGS
-- ============================================================================

local Settings = {
	-- === MAP CONFIGURATION ===
	MapSize = Vector3.new(512, 256, 512),  -- Total map dimensions (X, Y, Z)
	ChunkSize = 16,                         -- Size of generation chunks (smaller = less lag)
	Resolution = 4,                         -- Voxel resolution (4 = one check per 4 studs)
	Seed = 12345,                          -- Random seed for reproducible generation

	-- === BASE TERRAIN NOISE ===
	BaseNoise = {
		Frequency = 0.005,                 -- Low frequency = large mountains
		Amplitude = 120,                   -- High amplitude = extreme verticality
		Octaves = 3,                       -- Number of noise layers to combine
		Lacunarity = 2.0,                  -- Frequency multiplier per octave
		Persistence = 0.5,                 -- Amplitude multiplier per octave
	},

	-- === DETAIL NOISE ===
	DetailNoise = {
		Frequency = 0.025,                 -- High frequency = surface ruggedness
		Amplitude = 15,                    -- Low amplitude = fine details
		Octaves = 2,
	},

	-- === PLATEAU MASK ===
	PlateauNoise = {
		Frequency = 0.008,                 -- Medium frequency for plateau distribution
		Threshold = 0.3,                   -- Values above this create plateaus
		FlattenStrength = 0.7,             -- How much to flatten (0-1)
	},

	-- === 3D DENSITY NOISE (OVERHANGS/CAVES) ===
	DensityNoise = {
		Frequency = 0.02,                  -- 3D noise frequency
		Threshold = 0.35,                  -- Density threshold (higher = more solid)
		CaveIntensity = 0.15,              -- Additional cave carving threshold
		OverhangBias = 0.1,                -- Vertical bias for overhangs
	},

	-- === TERRAIN SHAPING ===
	ValleyExponent = 2.5,                  -- Exponent for valley sharpness (higher = sharper)
	BaseHeight = 64,                       -- Minimum terrain height

	-- === BIOME THRESHOLDS ===
	Biomes = {
		SnowHeight = 140,                  -- Height where snow begins
		GrassHeight = 40,                  -- Height where grass begins
		SteepSlopeAngle = 50,              -- Angle (degrees) for steep slope detection
		ValleyDepth = 50,                  -- Height considered valley floor
	},

	-- === PERFORMANCE ===
	YieldInterval = 4,                     -- Yield every N chunks to prevent timeout
}

-- ============================================================================
-- TERRAIN GENERATION SYSTEM
-- ============================================================================

local Terrain = workspace.Terrain
local RunService = game:GetService("RunService")

-- Clear existing terrain
Terrain:Clear()

-- ============================================================================
-- NOISE UTILITY FUNCTIONS
-- ============================================================================

-- Seeded noise function wrapper
local function SeededNoise(x, y, z, seed)
	return math.noise(x + seed, y + seed, z + seed)
end

-- Fractal Brownian Motion (Layered Noise)
local function FractalNoise(x, y, z, seed, frequency, amplitude, octaves, lacunarity, persistence)
	local total = 0
	local maxValue = 0
	local freq = frequency
	local amp = amplitude

	for i = 1, octaves do
		total = total + SeededNoise(x * freq, y * freq, z * freq, seed + i * 100) * amp
		maxValue = maxValue + amp
		freq = freq * lacunarity
		amp = amp * persistence
	end

	-- Normalize to maintain amplitude range
	return (total / maxValue) * amplitude
end

-- 2D Fractal Noise (for heightmap-based generation)
local function FractalNoise2D(x, z, seed, frequency, amplitude, octaves)
	local lacunarity = Settings.BaseNoise.Lacunarity
	local persistence = Settings.BaseNoise.Persistence
	return FractalNoise(x, 0, z, seed, frequency, amplitude, octaves, lacunarity, persistence)
end

-- 3D Density Check (for overhangs, caves, floating islands)
local function GetDensity(x, y, z, baseHeight)
	local settings = Settings.DensityNoise

	-- 3D Perlin noise for density
	local density = SeededNoise(
		x * settings.Frequency,
		y * settings.Frequency,
		z * settings.Frequency,
		Settings.Seed + 1000
	)

	-- Add vertical bias (easier to carve at higher elevations)
	local heightFactor = (y - baseHeight) / Settings.MapSize.Y
	density = density + settings.OverhangBias * heightFactor

	-- Additional cave carving layer
	local caveNoise = SeededNoise(
		x * settings.Frequency * 2,
		y * settings.Frequency * 2,
		z * settings.Frequency * 2,
		Settings.Seed + 2000
	)

	if math.abs(caveNoise) < settings.CaveIntensity then
		density = density - 0.3  -- Carve caves
	end

	return density
end

-- Calculate terrain height at given X, Z position
local function GetTerrainHeight(x, z)
	local seed = Settings.Seed

	-- Base terrain with fractal noise
	local baseHeight = FractalNoise2D(
		x, z, seed,
		Settings.BaseNoise.Frequency,
		Settings.BaseNoise.Amplitude,
		Settings.BaseNoise.Octaves
	)

	-- Detail layer
	local detailHeight = FractalNoise2D(
		x, z, seed + 500,
		Settings.DetailNoise.Frequency,
		Settings.DetailNoise.Amplitude,
		Settings.DetailNoise.Octaves
	)

	-- Combine base and detail
	local combinedHeight = baseHeight + detailHeight

	-- Apply valley exponent for sharp ravines
	local normalizedHeight = combinedHeight / (Settings.BaseNoise.Amplitude + Settings.DetailNoise.Amplitude)
	local valleyShape = math.sign(normalizedHeight) * math.abs(normalizedHeight) ^ Settings.ValleyExponent
	combinedHeight = valleyShape * (Settings.BaseNoise.Amplitude + Settings.DetailNoise.Amplitude)

	-- Plateau mask
	local plateauNoise = SeededNoise(
		x * Settings.PlateauNoise.Frequency,
		0,
		z * Settings.PlateauNoise.Frequency,
		seed + 1500
	)

	if plateauNoise > Settings.PlateauNoise.Threshold then
		-- Flatten to create plateau
		local targetHeight = math.floor(combinedHeight / 20) * 20  -- Snap to 20-stud intervals
		combinedHeight = combinedHeight * (1 - Settings.PlateauNoise.FlattenStrength) +
		                 targetHeight * Settings.PlateauNoise.FlattenStrength
	end

	-- Add base height offset
	return combinedHeight + Settings.BaseHeight
end

-- ============================================================================
-- MATERIAL ASSIGNMENT
-- ============================================================================

-- Calculate slope angle between current point and neighbors
local function CalculateSlope(x, y, z)
	local centerHeight = y
	local sampleDist = Settings.Resolution

	-- Sample heights around the point
	local heights = {
		GetTerrainHeight(x + sampleDist, z),
		GetTerrainHeight(x - sampleDist, z),
		GetTerrainHeight(x, z + sampleDist),
		GetTerrainHeight(x, z - sampleDist),
	}

	-- Calculate maximum height difference
	local maxDiff = 0
	for _, h in ipairs(heights) do
		maxDiff = math.max(maxDiff, math.abs(h - centerHeight))
	end

	-- Convert to angle in degrees
	local angle = math.deg(math.atan(maxDiff / sampleDist))
	return angle
end

-- Assign material based on height, slope, and position
local function GetMaterial(x, y, z, terrainHeight, slope)
	local biomes = Settings.Biomes

	-- Steep slopes = Rock/Basalt
	if slope > biomes.SteepSlopeAngle then
		if y > biomes.SnowHeight then
			return Enum.Material.Glacier
		else
			return math.random() > 0.5 and Enum.Material.Rock or Enum.Material.Basalt
		end
	end

	-- High altitude flat areas = Snow/Slate
	if y > biomes.SnowHeight then
		return Enum.Material.Snow
	elseif y > biomes.SnowHeight - 20 then
		return Enum.Material.Slate
	end

	-- Mid altitude flat areas = Grass
	if y > biomes.GrassHeight then
		return math.random() > 0.7 and Enum.Material.LeafyGrass or Enum.Material.Grass
	end

	-- Valley floors = Mud/Ground
	if y < biomes.ValleyDepth then
		return math.random() > 0.6 and Enum.Material.Mud or Enum.Material.Ground
	end

	-- Default = Ground
	return Enum.Material.Ground
end

-- ============================================================================
-- CHUNK GENERATION
-- ============================================================================

local function GenerateChunk(chunkX, chunkY, chunkZ)
	local resolution = Settings.Resolution
	local chunkSize = Settings.ChunkSize

	-- Calculate world position
	local worldX = chunkX * chunkSize
	local worldY = chunkY * chunkSize
	local worldZ = chunkZ * chunkSize

	-- Region for FillRegion
	local region = Region3.new(
		Vector3.new(worldX, worldY, worldZ),
		Vector3.new(worldX + chunkSize, worldY + chunkSize, worldZ + chunkSize)
	):ExpandToGrid(resolution)

	-- Create material array for this region
	local size = region.Size / resolution
	local materials = table.create(size.X)
	local occupancy = table.create(size.X)

	-- Generate terrain data
	for x = 1, size.X do
		materials[x] = table.create(size.Y)
		occupancy[x] = table.create(size.Y)

		for y = 1, size.Y do
			materials[x][y] = table.create(size.Z)
			occupancy[x][y] = table.create(size.Z)

			for z = 1, size.Z do
				-- Calculate world position
				local wx = worldX + (x - 1) * resolution
				local wy = worldY + (y - 1) * resolution
				local wz = worldZ + (z - 1) * resolution

				-- Get terrain height at this X, Z position
				local terrainHeight = GetTerrainHeight(wx, wz)

				-- Default: solid below terrain height, air above
				local isSolid = wy <= terrainHeight

				-- Apply 3D density check for overhangs/caves
				if isSolid and wy > Settings.BaseHeight then
					local density = GetDensity(wx, wy, wz, Settings.BaseHeight)
					if density < Settings.DensityNoise.Threshold then
						isSolid = false  -- Create cavity (cave/overhang)
					end
				end

				-- Set occupancy
				if isSolid then
					occupancy[x][y][z] = 1

					-- Calculate slope for material assignment
					local slope = CalculateSlope(wx, wy, wz)
					materials[x][y][z] = GetMaterial(wx, wy, wz, terrainHeight, slope)
				else
					occupancy[x][y][z] = 0
					materials[x][y][z] = Enum.Material.Air
				end
			end
		end
	end

	-- Write to terrain
	Terrain:WriteVoxels(region, resolution, materials, occupancy)
end

-- ============================================================================
-- MAIN GENERATION LOOP
-- ============================================================================

local function GenerateTerrain()
	print("=".rep(60))
	print("ROGUE LINEAGE TERRAIN GENERATOR")
	print("=".rep(60))
	print(string.format("Map Size: %dx%dx%d", Settings.MapSize.X, Settings.MapSize.Y, Settings.MapSize.Z))
	print(string.format("Seed: %d", Settings.Seed))
	print(string.format("Chunk Size: %d", Settings.ChunkSize))
	print(string.format("Resolution: %d", Settings.Resolution))
	print("=".rep(60))

	local startTime = tick()

	-- Calculate number of chunks
	local chunksX = math.ceil(Settings.MapSize.X / Settings.ChunkSize)
	local chunksY = math.ceil(Settings.MapSize.Y / Settings.ChunkSize)
	local chunksZ = math.ceil(Settings.MapSize.Z / Settings.ChunkSize)
	local totalChunks = chunksX * chunksY * chunksZ

	print(string.format("Total Chunks: %d (%dx%dx%d)", totalChunks, chunksX, chunksY, chunksZ))
	print("Generating...")

	local chunkCount = 0

	-- Generate each chunk
	for cx = 0, chunksX - 1 do
		for cz = 0, chunksZ - 1 do
			for cy = 0, chunksY - 1 do
				GenerateChunk(cx, cy, cz)
				chunkCount = chunkCount + 1

				-- Progress reporting
				if chunkCount % 10 == 0 then
					local progress = (chunkCount / totalChunks) * 100
					local elapsed = tick() - startTime
					local eta = (elapsed / chunkCount) * (totalChunks - chunkCount)
					print(string.format("[%.1f%%] %d/%d chunks | Elapsed: %.1fs | ETA: %.1fs",
						progress, chunkCount, totalChunks, elapsed, eta))
				end

				-- Yield periodically to prevent timeout
				if chunkCount % Settings.YieldInterval == 0 then
					task.wait()
				end
			end
		end
	end

	local totalTime = tick() - startTime
	print("=".rep(60))
	print(string.format("GENERATION COMPLETE in %.2f seconds!", totalTime))
	print(string.format("Generated %d chunks", chunkCount))
	print("=".rep(60))
end

-- ============================================================================
-- EXECUTE GENERATION
-- ============================================================================

-- Run the generator
GenerateTerrain()
