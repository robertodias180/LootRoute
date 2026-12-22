-- Test runner: luajit tests/run.lua  (from the repo root)
-- Set ATLASLOOT_DIR to a folder holding the AtlasLootClassic* addon folders to also test against real AtlasLoot data.
package.path = "./tests/?.lua;" .. package.path
local stubs = require("wow_stubs")

local passed, failed = 0, 0
local T = {}

function T.eq(actual, expected, message)
	if actual ~= expected then
		error(("%sexpected %s, got %s"):format(message and (message .. ": ") or "", tostring(expected),
			tostring(actual)), 2)
	end
end

function T.near(actual, expected, message)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-6 then
		error(("%sexpected ~%s, got %s"):format(message and (message .. ": ") or "", tostring(expected),
			tostring(actual)), 2)
	end
end

function T.ok(value, message)
	if not value then
		error(message or "expected a true value", 2)
	end
end

function T.test(name, func)
	local ok, err = pcall(func)
	if ok then
		passed = passed + 1
		print("  ok   " .. name)
	else
		failed = failed + 1
		print("  FAIL " .. name .. "\n       " .. tostring(err))
	end
end

local files = { "test_scoring", "test_sources", "test_sets", "test_specs", "test_bis", "test_atlasloot_real", "test_ui_smoke" }
for _, name in ipairs(files) do
	print(name)
	stubs.Install()
	T.stubs = stubs
	T.ns = stubs.LoadCore(".")
	local chunk = assert(loadfile("tests/" .. name .. ".lua"))
	chunk(T)
end

print(("\n%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
