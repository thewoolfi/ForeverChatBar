-- Runs every tests/test_*.lua in its own lua5.1 process (a fresh game mock each).
-- From the repository root: lua5.1 tests/run.lua
local files = {}
local p = assert(io.popen("ls tests/test_*.lua"))
for line in p:lines() do files[#files + 1] = line end
p:close()

local failed = 0
for _, file in ipairs(files) do
    local out = assert(io.popen("lua5.1 " .. file .. " 2>&1; echo \"exit:$?\""))
    local text = out:read("*a")
    out:close()
    local code = tonumber(text:match("exit:(%d+)%s*$"))
    text = text:gsub("exit:%d+%s*$", "")
    if code == 0 then
        io.write(text)
    else
        failed = failed + 1
        io.write("FAIL ", file, "\n", text, "\n")
    end
end
print(("%d test files, %d failed"):format(#files, failed))
os.exit(failed == 0 and 0 or 1)
