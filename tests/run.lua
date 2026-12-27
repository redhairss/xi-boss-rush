-- luajit tests/run.lua <server folder>: both tests against that server's own code
local server, all = assert(arg[1], 'give the server folder'), true
for _, t in ipairs({ { 'tests/test_boss_rush.lua', 'boss_rush.lua' }, { 'tests/test_squads.lua', 'boss_rush_squads.lua' } }) do
    local pipe = io.popen(string.format('luajit %s mod/files/boss_rush/lua/%s "%s" 2>&1', t[1], t[2], server)); local text = pipe:read('*a'); pipe:close()
    print(text); all = all and text:match('(%d+) passed, 0 failed') ~= nil
end
print(all and 'ALL PASSED' or 'FAILED'); os.exit(all and 0 or 1)
