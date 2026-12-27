-- luajit tests/test_squads.lua boss_rush_squads.lua <server folder>: the squads, with the server's own check of rule sets
local FILE, ROOT = arg[1], arg[2]
package.path = ROOT .. '/?.lua;' .. ROOT .. '/scripts/?.lua;' .. package.path
local real, logged, passed, failed = print, {}, 0, 0; print = function(s) logged[#logged + 1] = tostring(s) end
local function check(ok, what) if ok then passed = passed + 1 else failed = failed + 1; real('FAILED: ' .. what) end end
bit = bit or require('bit'); xi = setmetatable({}, { __index = function(t, k) local v = {}; rawset(t, k, v); return v end })
for f in io.popen('ls "' .. ROOT .. '"/scripts/enum/*.lua'):lines() do pcall(dofile, f) end
package.preload['modules/module_utils'] = function() return true end
local hooks = {}; Module = { new = function() return { addOverride = function(_, n, f) hooks[n] = f end } end }; super = function() end
xi.module = { registerCommand = function() end }; xi.settings = { main = {}, map = {} }; xi.squad = { alliancesOn = function() return false end }
pcall(dofile, ROOT .. '/scripts/globals/gambits.lua')
local fileSets = {}; package.preload['modules/custom/lua/squad_rulesets_data'] = function() return { format = 'xifo-ruleset-store', version = 1, sets = fileSets } end
for l in io.popen('grep -ohE "Squad[A-Za-z0-9]*Engine" "' .. ROOT .. '"/modules/custom/lua/squad_rulesets.lua | sort -u'):lines() do _G[l] = function() return true end end
SquadApplyWeaponSkills = SquadApplyWeaponSkills or function() return true end; SquadPartyCountHp = SquadPartyCountHp or function() return true end
local rules = require('modules/custom/lua/squad_rulesets')
xi.bossRush = { settings = { minLevel = 70 } }; assert(loadfile(FILE))(); local R = xi.bossRush
for _, s in ipairs(R.squadSets) do local bad = rules.setProblems(s); check(#bad == 0, s.name .. ': ' .. table.concat(bad, '; ')) end check(#R.squadSets == 6, 'six sets')
check(#rules.load().list == 0, 'nothing of ours before'); hooks['xi.server.onServerStart'](); local st = rules.load(); check(#st.list == 6 and st.byNum[9612].name == 'SAM - Boss Rush' and st.byNum[9612].owner == nil and st.byNum[9612].readonly, 'added in memory')
R.addSquadSets(); check(#rules.load().list == 6, 'once')
fileSets = { { format = 'xifo-ruleset', version = 1, num = 9603, id = 'mine', name = 'Mine', job = 'WHM', rules = { { id = 'r1', on = true, target = 'SELF', cond = { 'ALWAYS' }, action = { 'ja', 'BENEDICTION' } } } } }; rules.loaded = nil
st = rules.load(); check(st.byNum[9603].id == 'mine' and #st.list == 6, 'a number somebody uses stays theirs'); fileSets = {}; rules.loaded = nil
package.loaded['modules/custom/lua/squad_rulesets'] = nil; hooks['xi.server.onTimeServerTick'](); rules = require('modules/custom/lua/squad_rulesets'); check(#rules.load().list == 6, 'again after the server loaded its code anew')
local swaps, saves = 0, 0; package.loaded['modules/custom/lua/squad_jobs'] = { swapJobSettings = function() swaps = swaps + 1 end, roleVar = function(i) return 'role' .. i end }
local squad; function GetSquad() return squad end; function SetSquadJob(id, job, level) for _, m in ipairs(squad) do if m.id == id then m.jobs[job] = { level = level } end end end; function SaveSquadMate(_, slot, m) assert(squad[slot] == m); saves = saves + 1 end; function squadAutoEquip() return 1 end
local function mates(n) squad = {}; for i = 1, n do squad[i] = { id = 100 + i, slot = i, name = 'Mate' .. i, mjob = i, sjob = 1, jobs = { [i] = { level = 75 } } } end end
local function player() return { vars = {}, said = {}, lvl = 75, getID = function() return 1 end, getName = function() return 'Leader' end, getMainLvl = function(s) return s.lvl end, isEngaged = function(s) return s.busy end,
    getCharVar = function(s, k) return s.vars[k] or 0 end, setCharVar = function(s, k, v) assert(type(v) == 'number'); s.vars[k] = v end, timer = function(s, _, f) f(s) end, printToPlayer = function(s, t, c) assert(c); s.said[#s.said + 1] = t end,
    customMenu = function(s, m) local b = #m.title + 2; for _, o in ipairs(m.options) do b = b + #o[1] + 2 end assert(b <= 150, 'menu ' .. b); s.menu = m end } end
local function said(p, w) for _, l in ipairs(p.said) do if l:find(w, 1, true) then return true end end return false end
for n, l in ipairs(R.lineups) do for _, count in ipairs({ 1, 3, 5, 7 }) do
    mates(count); local p, what = player(), l.key .. ' x' .. count; R.squadMenu(p); check(p.menu.options[n][1] == l.name and #p.menu.options == 4, what .. ': offered'); saves = 0; p.menu.options[n][2](p); check(saves == 0 and said(p, 'raises those jobs to your level (75)'), what .. ': told first')
    p.menu.options[2][2](p); check(saves == 0, what .. ': No changes nothing'); p.menu.options[1][2](p); check(saves == math.min(count, 5) and said(p, 'Before: ') and said(p, 'Now: '), what .. ': done')
    local have = {}; for i = 1, math.min(5, count) do local m = squad[i]; have[m.mjob] = (have[m.mjob] or 0) + 1; check(m.jobs[m.mjob].level == 75 and m.jobs[m.sjob].level >= 37, what .. ': levels'); check(rules.selectedNum(p, m.id, m.mjob) == 9600 + m.mjob, what .. ': gambits'); check(rules.resolve(p, m.id, m.mjob, nil, true) ~= nil, what .. ': found again') end
    if count >= 5 then for _, pair in ipairs(l.jobs) do check(have[pair[1]] == 1, what .. ': each job once') end end; if count == 7 then check(squad[6].mjob == 6 and squad[7].mjob == 7, what .. ': the others stay') end; check(said(p, 'fewer than five') == (count < 5), what .. ': told when short')
end end
mates(5); local p = player(); rules.select(p, 103, 3, 5); R.setSquad(p, R.lineups[1]); check(rules.selectedNum(p, 103, 3) == 5 and said(p, 'Mate3: your own gambit set was kept'), 'their own set stays')
for what, f in pairs({ hardcore = function(q) q.vars['[HC]Mode'] = 1 end, low = function(q) q.lvl = 69 end, fighting = function(q) q.busy = true end, running = function() R.run = { humans = { true } } end, alone = function() squad = {} end }) do
    mates(5); R.run = nil; local q = player(); f(q); saves = 0; R.squadMenu(q); check(not q.menu and #q.said == 1, what .. ': refused'); R.setSquad(q, R.lineups[1]); check(saves == 0, what .. ': nothing changed') end
real(passed .. ' passed, ' .. failed .. ' failed')
