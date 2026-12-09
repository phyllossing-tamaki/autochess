-- Align one bench tile's upper railing by copying the reference pixel band.
-- Run:
-- aseprite --batch target.png --script-param reference=reference.png ^
--   --script-param output=aligned.png --script align_bench_rail.lua

local reference_path = app.params.reference
local output_path = app.params.output
local band_height = tonumber(app.params.band_height or "8")
local sprite = app.activeSprite

assert(reference_path and output_path, "reference and output script params are required")
assert(sprite and #sprite.cels > 0, "open a target PNG before running this script")

local reference = Image{ fromFile=reference_path }
local target = sprite.cels[1].image
assert(reference.width == target.width and reference.height == target.height,
	"reference and target dimensions must match")
assert(band_height > 0 and band_height <= target.height, "invalid band height")

-- Aseprite copies these pixels without resampling or palette conversion.
for y = 0, band_height - 1 do
	for x = 0, target.width - 1 do
		target:putPixel(x, y, reference:getPixel(x, y))
	end
end

app.command.SaveFileAs{ filename=output_path }
print("Copied reference railing rows 0-" .. (band_height - 1) .. " to " .. output_path)
