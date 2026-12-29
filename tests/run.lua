local root = debug.getinfo(1, "S").source:match("^@(.*)/tests/run%.lua$") or "."
package.path = root .. "/?.lua;" .. root .. "/tests/?.lua;" .. package.path

local files = {
    "tests/protocol_test.lua",
    "tests/matches_test.lua",
    "tests/zone_test.lua",
}

local passed, failed = 0, 0
for _, file in ipairs(files) do
    local chunk, loadErr = loadfile(root .. "/" .. file)
    if not chunk then
        print("FAIL " .. file .. ": " .. tostring(loadErr))
        failed = failed + 1
    else
        local ok, err = pcall(function()
            chunk("Soulbound", {})
        end)
        if ok then
            print("PASS " .. file)
            passed = passed + 1
        else
            print("FAIL " .. file .. ": " .. tostring(err))
            failed = failed + 1
        end
    end
end

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
