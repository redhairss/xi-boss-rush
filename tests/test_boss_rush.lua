-- Boss Rush against a pretend server. Reads the real item numbers, skill lists and equipment table; changes nothing.
--   luajit tests/test_boss_rush.lua boss_rush.lua <server folder>
local FILE, ROOT = arg[1], arg[2]
local passed, failed, show = 0, 0, print
local function check(ok, what) if ok then passed = passed + 1 else failed = failed + 1; show('FAILED: ' .. what) end end

-- the real enums, then the pretend server
xi = {}; bit = require('bit')
for f in io.popen('ls "' .. ROOT .. '/scripts/enum/"'):lines() do pcall(dofile, ROOT .. '/scripts/enum/' .. f) end
package.preload['modules/module_utils'] = function() return true end
local hooks, cmds, svars, T, mobs, players, nextId, spawned = {}, {}, {}, 1000, {}, {}, 1, {}
super = function() end
Module = { new = function() return { addOverride = function(_, n, f) hooks[n] = f end } end }
xi.module = { registerCommand = function(n, c) cmds[n] = c end }
local brennerWhy
xi.ballista = { games = { brenner = { whyClosed = function() return brennerWhy end } }, isField = function(z) return z == xi.zone.ABDHALJS_ISLE_PURGONORGO end }
function GetSystemTime() return T end
function GetServerVariable(k) return svars[k] or 0 end
function SetServerVariable(k, v) svars[k] = v end
function BotIsBot(id) return players[id] and players[id].bot or false end
function GetPlayerByID(id) local p = players[id]; return p and not p.bot and not p.offline and p or nil end
function GetMobByID(id) return mobs[id] end
function DespawnMob(id) if mobs[id] then mobs[id].up = false end end
local logged = {}; local realprint = print
print = function(s) logged[#logged + 1] = tostring(s) end

local E = {}; E.__index = E
local ARENA = xi.zone.ABDHALJS_ISLE_PURGONORGO
function E:getID() return self.id end
function E:isPC() return true end
function E:getZoneID() return self.zone end
function E:getZone() local z = self.zone; return { getTypeMask = function() return z == ARENA and 0 or xi.zoneType.CITY end } end
function E:updateHealth() self.healths = (self.healths or 0) + 1 end
function E:getMainLvl() return self.lvl end
function E:getMainJob() return self.job end
function E:getName() return self.name end
function E:getMaxHP() return self.maxhp end
function E:getMaxMP() return 500 end
function E:getHP() return self.hp end
function E:getHPP() return math.ceil(self.hp * 100 / self:getMaxHP()) end
function E:setHP(v) self.hp = math.max(0, math.min(v, self:getMaxHP())) end
function E:setMP() end
function E:isAlive() return self.hp > 0 end
function E:isDead() return self.hp <= 0 end
function E:isEngaged() return self.engaged or false end
function E:hasEnmity() return false end
function E:getBattlefield() end
function E:getInstance() end
function E:inMogHouse() return self.mog or false end
function E:isInEvent() return self.event or false end
function E:getPos() return { x = self.x, y = self.y, z = self.z, rot = self.rot } end
function E:setPos(x, y, z, rot, zone)
    self.x, self.y, self.z, self.rot = x, y, z, rot
    if zone and zone ~= self.zone then
        self.zone = zone
        for _, m in ipairs(self.party) do if m.bot and not self.slow and not xi.ballista.isField(zone) then m.zone = zone end end
        hooks['xi.player.onGameIn'](self, false, true)
    end
end
function E:getCharVar(k) return self.vars[k] or 0 end
function E:getLocalVar(k) return self.lv and self.lv[k] or 0 end
function E:setLocalVar(k, v) self.lv = self.lv or {}; self.lv[k] = v end
function E:getMod(k) return self.pm and self.pm[k] or 0 end
function E:addMod(k, v) assert(k and v ~= 0, 'addMod'); self.pm = self.pm or {}; self.pm[k] = (self.pm[k] or 0) + v end
function E:delMod(k, v) assert(k and v ~= 0, 'delMod'); self.pm = self.pm or {}; self.pm[k] = (self.pm[k] or 0) - v end
function E:setCharVar(k, v) assert(v == math.floor(v), 'whole number for ' .. k); self.vars[k] = v end
function E:printToPlayer(t, c) assert(c, 'a channel'); if c == xi.msg.channel.NS_LINKSHELL then self.ls = self.ls or {}; self.ls[#self.ls + 1] = t; assert(#t <= 100, 'short'); return end self.said[#self.said + 1] = t end
function E:timer(ms, f) f(self) end
function E:customMenu(m) self.menu = m; local size = #m.title + 1; for _, o in ipairs(m.options) do size = size + #o[1] + 1 end; if m.title == 'Pick a blessing' then check(size <= 145, 'the blessing menu fits: ' .. size) end end
function E:objectiveUtility(o)
    if o == nil then self.shown = nil; return end
    if o.bars and o.bars[1] then self.titles = self.titles or {}; for _, b in ipairs(o.bars) do self.titles[b.title] = o.countdown or true end end
    if not xi.bossRush.settings.screenBars then assert(o.bars == nil and o.countdown, 'the timer only') self.shown = o; return end
    assert(o.bars and #o.bars >= 1 and #o.bars <= 6, 'one to six bars'); assert(o.countdown == nil or o.countdown > 0 and o.countdown == math.floor(o.countdown), 'countdown')
    for _, b in ipairs(o.bars) do assert(#b.title >= 1 and #b.title <= 16, 'bar title ' .. b.title); assert(b.value >= 0 and b.value <= 100 and b.value == math.floor(b.value), 'bar value') end
    self.shown = o; self.shows = (self.shows or 0) + 1
end
function E:countdown() error('leaves a 000 on the screen') end
function E:getPartyWithTrusts() return self.party end
function E:getAlliance() return self.party end
function E:delStatusEffect(e) self.fx[e] = nil end
function E:delStatusEffectSilent(e) self.fx[e] = nil end
function E:addStatusEffect(e, t) assert(e and t.origin and t.duration > 0, 'effect'); if self.gain then self:gain(e) else self.fx[e] = true end end
function E:hasStatusEffect(e) return self.fx[e] or false end
function E:hasRaiseTractorMenu() return self.raise or false end
function E:sendRaise() self.raise = true; if self.accepts then self.raise, self.hp = false, 1 end end
function E:hasItem(i, bag) return (self.items[i] or 0) > 0 end
function E:getEquipID(s) return self.worn[s] or 0 end
function E:getFreeSlotsCount() return self.free end
function E:addItem(i) if self.noAdd then return false end self.items[i] = (self.items[i] or 0) + 1; return true end
function E:delItem(i) if self.noDel == i or not self:hasItem(i) then return false end self.items[i] = self.items[i] - 1; return true end

local function new(name, job, lvl, bot)
    nextId = nextId + 1
    local p = setmetatable({ id = nextId, name = name, job = job, lvl = lvl or 75, bot = bot, zone = xi.zone.RULUDE_GARDENS, x = -12.34, y = 3, z = 45.67, rot = 64,
        maxhp = 1200, hp = 1200, vars = {}, said = {}, fx = {}, items = {}, worn = {}, free = 5, accepts = true }, E)
    p.party = { p }; players[p.id] = p
    return p
end
local function squad(n, job2)
    local a = new('Leader', xi.job.DRK)
    local jobs = { job2 or xi.job.WHM, xi.job.PLD, xi.job.BLM, xi.job.BRD, xi.job.WAR }
    for i = 2, n do local b = new('Mate' .. i, jobs[(i - 2) % 5 + 1], 75, true); a.party[i] = b; b.party = a.party end
    return a
end

-- mobs keep modifiers the way the server does: 16 bits each
local M = setmetatable({}, { __index = E }); M.__index = M
function M:setMod(k, v) assert(v >= -32768 and v <= 32767, 'a modifier holds 16 bits'); self.mods[k] = math.floor(v) end
function M:updateHealth() self.maxhp = 3000 + (self.mods[xi.mod.HP] or 0) + (self.mods[xi.mod.BASE_HP] or 0) + (self.mods[xi.mod.FOOD_HP] or 0); self.hp = math.min(self.hp, self.maxhp) end
function M:setMobMod(k, v) assert(v and v >= -32768 and v <= 32767 and k, 'mob modifier'); self.mm[k] = v end
function M:setSpawn() end
function M:setAllegiance(v) self.side = v end
function M:spawn() self.up = true; self.hp = 3000 end
function M:isSpawned() return self.up end
function M:getTarget() return self.target end
function M:updateEnmity(t) self.target = t; self:enmity(t); self.knows = self.knows or {}; self.knows[t.id] = true end
function M:getWeaponDmg() return math.floor((self.lvl + 2) * (self.mm[xi.mobMod.BASE_DAMAGE_MULTIPLIER] or 100) / 100) + (self.mm[xi.mobMod.BASE_DAMAGE_MODIFIER] or 0) end
function M:enmity(t) self.hate = self.hate or {}; self.hate[t.id] = self.hate[t.id] or { 0, 0 }; return self.hate[t.id] end
function M:getCE(t) return self:enmity(t)[1] end
function M:getVE(t) return self:enmity(t)[2] end
function M:setCE(t, v) assert(v == math.floor(v) and v >= 0 and v <= 30000, 'enmity ' .. v); self:enmity(t)[1] = v end
function M:lowerEnmity(t, p) local e = self:enmity(t); e[1], e[2] = math.floor(e[1] * (1 - p / 100)), math.floor(e[2] * (1 - p / 100)) end
function M:setUntargetable(v) self.ghost = v end
function E:checkDistance(o) return self.far or 5 end
function M:getCurrentAction() return self.casting and xi.action.category.MAGIC_CASTING or 0 end
function M:castSpell(id, t) if id == xi.magic.spell.CURE_III then self.signed = self.fx[xi.effect.DEDICATION] or false end assert(type(id) == 'number' and t, 'spell and target'); self.casts = self.casts or {}; self.casts[#self.casts + 1] = { id, t }; if not self.fizzle then self.on.MAGIC_USE(self, t) end end
function M:setTP(v) self.tp = v end
function M:addListener(e, _, f) self.on[e] = f end
function M:gain(e) self.fx[e] = true; if self.on.EFFECT_GAIN then self.on.EFFECT_GAIN(self, { getEffectType = function() return e end }) end end
function M:hurt(n) self.hp = math.max(0, self.hp - n); if self.hp == 0 then self.up = false; if self.on.DEATH then self.on.DEATH(self) end end end
local noMobs
local zone = { findClosestNavPoint = function(_, p) return p end, canReach = function() return true end }
function zone:insertDynamicEntity(t)
    if noMobs then return nil end
    assert(t.objtype ~= xi.objType.MOB or (t.groupId and t.groupZoneId and t.template and t.templateZone == t.groupZoneId), 'a monster needs its group (v0.5.8) and its template (v0.5.9)')
    nextId = nextId + 1
    local m = setmetatable({ id = nextId, t = t, name = t.name, zone = ARENA, lvl = t.minLevel, x = t.x, y = t.y, z = t.z, maxhp = 3000, hp = 0, tp = 0, mods = {}, mm = {}, on = {}, fx = {}, vars = {}, said = {}, party = {} }, M)
    mobs[m.id] = m; spawned[#spawned + 1] = m
    return m
end
function GetZone() return zone end

assert(loadfile(FILE))(); local R = xi.bossRush; local CHANCE = R.rivalChance; R.rivalChance = 0 -- (part 13 is about the rivals)
R.settings.screenBars = true -- (off as it comes: the last part before 13)
local function tick(n) for _ = 1, n or 1 do T = T + 2; hooks['xi.server.onTimeServerTick']() end end
local function cmd(p, w) cmds.bossrush.onTrigger(p, w) end
local function said(p, t) for _, l in ipairs(p.said) do if l:find(t, 1, true) then return true end end return false end
local function boss() return R.run and R.run.fight and mobs[R.run.fight.id] end
local function reset() R.run, R.fallen, R.lastRun, svars, brennerWhy, noMobs = nil, {}, nil, {}, nil, nil end
local function untilBoss() local n = 0; while R.run and not boss() do tick(); n = n + 1; assert(n < 200, 'no boss came') end return boss() end
local function menuPick(p, text) for _, o in ipairs(p.menu.options) do if o[1]:find(text, 1, true) then o[2](p); return true end end return false end

-- 0 what the bosses are made from is an enemy: its group is on no side, its pool has no ally's name marks, and it hits normally
local function row(file, first, last) for l in io.lines(ROOT .. '/sql/' .. file) do if l:find(first, 1, true) and (not last or l:find(last)) then local f = {}; for v in (l:match('VALUES %((.*)%);') .. ','):gmatch('([^,]*),') do f[#f + 1] = v end return f end end end
local OLD = io.open(ROOT .. '/sql/mob_groups.sql') -- (Forever v0.5.8 and older; v0.5.9 has templates in the zones' mobs.yaml)
if OLD then
    OLD:close()
    local grp = row('mob_groups.sql', '(' .. R.body.group .. ',', '^[^,]*,%d+,' .. R.body.zone .. ','); check(grp and grp[10] == '0', 'the group is on no side')
    local pool = grp and row('mob_pools.sql', 'VALUES (' .. grp[2] .. ','); check(pool and pool[17] == '0' and pool[23] == '0' and pool[9] == '240' and pool[10] == '100', 'the pool is a plain enemy')
else
    local f = io.open(ROOT .. '/data/zones/everbloom_hollow/mobs.yaml'); local yaml = '\n' .. f:read('*a'); f:close()
    local block = yaml:match('\n  ' .. R.body.template .. ':\n(.-)\n\n'); check(block and block:find('species:', 1, true), 'the template is there')
    check(R.body.zone == 86 and block and not block:find('allegiance', 1, true) and not block:find('allied', 1, true), 'and it is a plain enemy')
end

-- 1 the pool against the server's data
-- the look, written the way the server's own table has it: the same 42 letters as a real monster with that model
local looks = {}
if io.open(ROOT .. '/sql/mob_pools.sql') then for l in io.lines(ROOT .. '/sql/mob_pools.sql') do local x = l:match(',(0x0000%x+),'); if x then looks[x:upper()] = true end end end
local inZones, exact = {}, 0
local pipe = io.popen("grep -rhA1 'type:  *standard' '" .. ROOT .. "/data/zones' --include=mobs.yaml"); for l in pipe:lines() do local id = l:match('model:%s*(%d+)%s*$'); if id then inZones[tonumber(id)] = true end end pipe:close()
for _, b in ipairs(R.pool) do for _, k in ipairs({ b, b.helper }) do
    local x = R.lookOf(k.look); local same = looks[x:upper()]; if same then exact = exact + 1 end
    check(#x == 42 and tonumber(x:sub(7, 8), 16) + 256 * tonumber(x:sub(9, 10), 16) == k.look and (same or inZones[k.look]), k.name .. ': a monster the server knows, ' .. x)
end end
check(exact >= 6 or not next(looks), 'written the way the server writes them: ' .. exact) -- (only the older servers have a table of them)
local known = {}
for l in io.lines(ROOT .. '/data/mob_skills.yaml') do local id = l:match('^    id:%s*(%d+)'); if id then known[tonumber(id)] = true end end
for _, b in ipairs(R.pool) do if b.moves then
    local want = ({ ['Mourning Ossric'] = 3, Skarnwing = 2, Thunderhoof = 2, ['Duke Malvorath'] = 4 })[b.name]
    check(#b.moves == want, b.name .. ': no move is missing'); for _, id in ipairs(b.moves) do check(known[id], b.name .. ': move ' .. id) end
end end
local lists, cur = {}, nil
for l in io.lines(ROOT .. '/data/mob_skill_lists.yaml') do local id = l:match('^%s+id:%s*(%d+)'); if id then lists[tonumber(id)] = true end end
for _, b in ipairs(R.pool) do
    for _, k in ipairs({ b, b.helper }) do
        check(#k.name <= 15, k.name .. ': name fits'); check(lists[k.skills], k.name .. ': skill list exists')
    end
    for h = 1, 3 do
        local c = h > 1 and R.harden(b, h) or b
        for _, t in ipairs(c.tricks) do check(R.start[t] and R.tricks[t] and R.mixedTricks[t], b.name .. ': trick ' .. tostring(t)) end
    end
end

-- 2 every boss, both modes, alone and with six: tricks run, HP is as asked, it can be beaten
for _, b in ipairs(R.pool) do for _, hard in ipairs({ false, true }) do for _, n in ipairs({ 1, 6 }) do
    reset(); local k = squad(n); local what = string.format('%s %s x%d', b.name, hard and 'hard' or 'normal', n)
    check(R.begin(k, hard), what .. ': starts'); R.run.bosses = { hard and R.harden(b) or b }
    local m = untilBoss(); local tr = R.run.bosses[1]
    local _, want = R.strength(tr, n, 75, n > 1, 0)
    check(m:getMaxHP() == want, what .. ': HP ' .. m:getMaxHP() .. ' of ' .. want)
    check(m.t.modelHitboxSize > 0.9 and m.t.modelHitboxSize < 5, what .. ': hitbox in yalms, ' .. m.t.modelHitboxSize)
    check(m.mm[xi.mobMod.NO_AGGRO] == 1, what .. ': waits')
    local might = R.might[b.tier]; check(m.mods[xi.mod.ATT] == might.attack and m.mods[xi.mod.ACC] == might.accuracy and m.mods[xi.mod.DOUBLE_ATTACK] == might.double and m.mods[xi.mod.REGAIN] == might.regain, what .. ': hits like a real one')
    check(m.mods[xi.mod.TRIPLE_ATTACK] == might.triple, what .. ': triple attack')
    do  -- plain hits carry the extra weapon damage, special moves don't, and it always comes back
        local key, _, _, pct = xi.mobMod.BASE_DAMAGE_MODIFIER, R.strength(tr, n, 75, n > 1, 0)
        local extra = math.floor(might.weapon * pct / 150)
        check(m.mm[key] == extra and extra > 0, what .. ': weapon damage ' .. tostring(m.mm[key]) .. ' of ' .. extra)
        m.on.WEAPONSKILL_STATE_ENTER(m, 1); check(m.mm[key] == 0, what .. ': a special move goes without'); check(k.shown and (k.shown.bars[1].title == 'Combo' or k.shown.bars[2] and k.shown.bars[2].title == 'Combo'), what .. ': its name on the screen')
        m.on.WEAPONSKILL_STATE_EXIT(m, 1, true); check(m.mm[key] == extra, what .. ': back on')
        m.on.WEAPONSKILL_STATE_ENTER(m, 1); tick(6); check(m.mm[key] == extra, what .. ': back on when the end is never told')
    end
    check(m.t.specialSpawnAnimation == false, what .. ': comes out the normal way'); check(m.mods[xi.mod.HASTE_MAGIC] == might.haste * 100, what .. ': haste')
    check(m.t.look == R.lookOf(b.look), what .. ': drawn as a monster')
    check(m.t.modelSize == (b.tier == 'final' and 3 or 2) and math.floor(m.t.entityFlags / 2) % 4 == m.t.modelSize, what .. ': size and flags agree')
    if b.moves then
        local ok = {}; for _, id in ipairs(b.moves) do ok[id] = true end; local seen = {}
        for _ = 1, 200 do local id = m.t.onMobMobskillChoose(m, k, 1); check(ok[id], what .. ': only its own moves'); seen[id] = true end
        for id in pairs(ok) do check(seen[id], what .. ': uses all of them') end
    else check(m.t.onMobMobskillChoose == nil, what .. ': the plain list') end
    if n == 6 then
        local mate = k.party[2]; mate.fx[xi.effect.SILENCE] = true; tick(3); check(mate.fx[xi.effect.SILENCE], what .. ': silenced'); tick(6); check(not mate.fx[xi.effect.SILENCE], what .. ': not for long')
    end
    if n == 6 then k.party[3].hp = 300 end
    m.target = k; local both, steps = false, 0
    while R.run and R.run.phase == 'fight' and steps < 400 do
        steps = steps + 1
        if m:isAlive() then m:hurt(math.ceil(m:getMaxHP() * 0.01)) end
        if (m.mods[xi.mod.UDMGPHYS] or 0) < 0 and (m.mods[xi.mod.UDMGMAGIC] or 0) < 0 then both = true end
        tick()
    end
    local last = ''; for _, l in ipairs(logged) do if l:find('fight: ' .. b.name, 1, true) then last = l end end
    check(last:find('beaten after %d+ s') and (n == 1 or last:find('Mate3 25%%')), what .. ': the fight is in the log: ' .. last)
    check(not both, what .. ': never guarded against both'); check(R.run and R.run.phase == 'done', what .. ': beaten')
    for _, t in ipairs({ 'shell', 'ward', 'prayer', 'charge', 'flurry', 'helpers' }) do
        for _, h in ipairs(tr.tricks) do if h == t then
            local line = ({ shell = 'is guarded!', ward = 'is warded!', prayer = 'begins to pray!', charge = 'winds up', flurry = 'in a flurry for', helpers = 'calls for help!' })[t]
            check(said(k, line), what .. ': announces ' .. t)
            local title = ({ shell = 'Use magic!', ward = 'Use weapons!', prayer = 'Stun or silence!', charge = 'Stun it now!', flurry = 'Heal the tank!', helpers = 'Helpers coming!' })[t]
            local heard = false; for _, l in ipairs(k.ls or {}) do heard = heard or l == '[Boss Rush] ' .. title .. ' (' .. b.name .. ')' end; check(heard == (t ~= 'helpers'), what .. ': in the linkshell color: ' .. title)
            check(type((k.titles or {})[title]) == 'number', what .. ': on the screen with its seconds: ' .. title)
        end end
    end
    check(k.vars['[BossRush]Marks'] == (b.marks + 2 + (said(k, 'Grade S!') and 1 or 0)) * (hard and 2 or 1), what .. ': marks'); tick(15); check(k.zone == xi.zone.RULUDE_GARDENS and not R.run and not k.shown, what .. ': home, nothing left on the screen')
    for _, s in ipairs(spawned) do assert(not s.up, what .. ': left standing ' .. s.name) end
end end end

-- 3 full runs
for _, hard in ipairs({ false, true }) do
    local told = {}; xi.lifeStats = { bossRush = function(p, what, h, v) assert(p == players[p.id] and h == hard); told[#told + 1] = what .. (what == 'clear' and (v > 0 and '' or '?') or '') end }
    reset(); local k = squad(6); k.vars['[BossRush]Clears'] = 1; cmd(k, hard and 'hard' or 'start'); check(k.zone == ARENA, 'on the island')
    local names = {}
    for i = 1, 5 do local m = untilBoss(); names[m.name] = true; m:hurt(1e6); tick() end
    check(table.concat(told, ' ') == 'run down down down down down clear', 'told to the stats: ' .. table.concat(told, ' ')); xi.lifeStats = nil
    check(k.vars['[BossRush]Marks'] == (hard and 26 or 13), 'a full clear without blessings, grade S: 10 + 2 + 1, twice in Hard'); check(names['Duke Malvorath'], 'the Duke is last')
    tick(12); check(not R.run and k.zone == xi.zone.RULUDE_GARDENS, 'sent home after the win'); check(math.abs(k.x + 12.34) < 0.02 and math.abs(k.z - 45.67) < 0.02 and k.rot == 64, 'to the same place')
    local again; for _, b in ipairs(R.drawBosses()) do if names[b.name] and b.name ~= 'Duke Malvorath' then again = b.name end end
    check(not again, 'last run\'s bosses sit out')
end

-- 4 a wipe, Raise taken
reset(); local k = squad(6); cmd(k, 'start'); untilBoss():hurt(1e6); tick(); untilBoss()
for _, p in ipairs(k.party) do p.hp, p.accepts = 0, true end
tick(); check(R.run.phase == 'lost' and k.vars['[BossRush]Ease'] == 1, 'a wipe'); tick(30); check(not R.run and k.zone ~= ARENA and k.vars['[BossRush]Marks'] == 1, 'home with the marks')
-- 4b the Raise taken late (bug 2)
reset(); k = squad(3); cmd(k, 'start'); untilBoss(); for _, p in ipairs(k.party) do p.hp, p.accepts = 0, false end
tick(60); check(not R.run and k.zone == ARENA and k.raise, 'still down after the run closed, Raise on offer'); k.raise = false; tick(); check(k.raise, 'offered again')
k.hp, k.raise = 1, false; tick(2); check(k.zone == xi.zone.RULUDE_GARDENS and next(R.fallen) == nil, 'LATE RAISE: sent home without a command')
-- 4c a restart, standing and knocked out
reset(); k = squad(1); k.zone = ARENA; k.vars['[BossRush]Zone'] = 243; hooks['xi.player.onGameIn'](k, true, false); check(k.zone == 243, 'a restart sends you home')
k.zone, k.hp, k.accepts = ARENA, 0, false; k.vars['[BossRush]Zone'] = 243; hooks['xi.player.onGameIn'](k, true, false); tick(); k.hp = 1; tick(2); check(k.zone == 243, 'also when you were knocked out')

-- 5 leaving, time, nobody left
reset(); k = squad(2); cmd(k, 'start'); untilBoss(); cmd(k, 'leave'); check(not R.run and k.zone == 243, 'leaving early')
reset(); k = squad(2); cmd(k, 'start'); untilBoss(); T = T + 91 * 60; tick(); check(not R.run and k.zone == 243, 'closed after 90 minutes')
reset(); k = squad(2); cmd(k, 'start'); untilBoss(); k.zone = 243; tick(20); check(not R.run, 'closed when everyone is gone')
-- 6 refusals
for what, f in pairs({ ['knocked out'] = function(p) p.hp = 0 end, ['level 70'] = function(p) p.lvl = 69 end, ['in a fight'] = function(p) p.engaged = true end,
    ['Mog House'] = function(p) p.mog = true end, ['conversation'] = function(p) p.event = true end }) do
    reset(); k = squad(2); f(k); cmd(k, 'start'); check(not R.run and said(k, what), 'refused: ' .. what)
end
reset(); k = squad(1); xi.ballista.match = { game = { zone = ARENA } }; cmd(k, 'start'); check(not R.run, 'refused: Brenner'); xi.ballista.match = nil
cmd(k, 'start'); tick(); check(xi.ballista.games.brenner.whyClosed() == 'a Boss Rush is using the island', 'Brenner waits for a run'); local k2 = squad(1); cmd(k2, 'start'); check(said(k2, 'already on'), 'one run at a time')
cmd(k, 'leave'); check(xi.ballista.games.brenner.whyClosed() == nil, 'Brenner is open again'); brennerWhy = 'x'; check(xi.ballista.games.brenner.whyClosed() == 'x', 'and keeps its own reasons')
reset(); k = squad(6); k:setPos(0, 0, 0, 0, ARENA); check(k.party[2].zone ~= ARENA, 'no run: the squad stays off the island'); k:setPos(0, 3, 0, 0, xi.zone.RULUDE_GARDENS)
cmd(k, 'start'); for i = 2, 6 do check(k.party[i].zone == ARENA, 'the squad follows onto the island') end; local bm = untilBoss(); check(bm.side == xi.allegiance.MOB and bm.t.allegiance == xi.allegiance.MOB, 'the boss is an enemy'); check(R.run.fight.count == 6, 'six are counted')
cmd(k, 'leave'); check(xi.ballista.isField(ARENA), 'after the run the island is a field again'); local f1 = xi.ballista.isField; tick(3); check(xi.ballista.isField == f1, 'wrapped once')
reset(); k = squad(1); noMobs = true; cmd(k, 'start'); tick(10); check(not R.run and k.zone == 243, 'a boss that cannot appear ends the run')

-- 7 breaking a prayer and a wind-up
local function trick(name, bossName)
    reset(); local p = squad(6); R.begin(p); for _, b in ipairs(R.pool) do if b.name == bossName then R.run.bosses = { b } end end
    local m = untilBoss(); m.target = p; m:hurt(math.ceil(m:getMaxHP() * 0.36)); if name == 'charge' then m.hp = math.floor(m:getMaxHP() * 0.74) end
    tick(); assert(R.run.fight[name], name .. ' did not start'); local other = name == 'charge' and 'prayer' or 'charge'
    check(m.fx[R.signs[name]] and not m.fx[R.signs[other]], 'the sign of a ' .. name .. ' is up'); return m, p
end
local m, p = trick('prayer', 'Kuu Zhaa Vesper'); m:hurt(math.ceil(m:getMaxHP() * 0.09)); tick(); check(R.run.fight.prayer, '9% does not break a prayer'); m:hurt(math.ceil(m:getMaxHP() * 0.012)); tick(); check(said(p, 'The prayer is broken!'), '10% breaks a prayer')
m, p = trick('prayer', 'Kuu Zhaa Vesper'); m:gain(xi.effect.STUN); m.fx[xi.effect.STUN] = nil; tick(); check(said(p, 'The prayer is broken!'), 'a stun between two ticks counts')
m, p = trick('prayer', 'Kuu Zhaa Vesper'); m:gain(xi.effect.SILENCE); tick(); check(said(p, 'The prayer is broken!'), 'silence')
m, p = trick('prayer', 'Kuu Zhaa Vesper'); local hp = m.hp; tick(6); check(m.hp > hp and said(p, 'finishes the prayer'), 'left alone it heals')
m, p = trick('charge', 'Brokk Mudfist'); m.tp = 900; m:hurt(math.ceil(m:getMaxHP() * 0.101)); tick(); check(said(p, 'wind-up is broken') and m.tp == 0, '10% breaks a wind-up')
m, p = trick('charge', 'Brokk Mudfist'); m:gain(xi.effect.STUN); m.fx[xi.effect.STUN] = nil; tick(); check(said(p, 'wind-up is broken'), 'a short stun breaks a wind-up')
m, p = trick('charge', 'Brokk Mudfist'); tick(6); check(m.tp == 3000, 'left alone it lets loose')

check(not m.fx[R.signs.charge], 'the sign is gone after it lets loose'); m, p = trick('prayer', 'Kuu Zhaa Vesper'); m:gain(xi.effect.SILENCE); tick(); check(not m.fx[R.signs.prayer], 'and after a broken prayer')

-- 8 scaling
do  -- the boss stays on the tank
    reset(); local k = squad(6); R.begin(k, false); local b = untilBoss(); local pld, dd = k.party[3], k.party[6]
    check(R.tankOf(k.party) == pld, 'the Paladin is the tank')
    b:enmity(dd)[1] = 5000; tick(); check(b:getCE(pld) == 0, 'a tank who did nothing gets nothing')
    b:enmity(pld)[1], b:enmity(pld)[2] = 100, 50; tick(); check(b:getCE(pld) + b:getVE(pld) == 6000, 'a fifth ahead: ' .. b:getCE(pld))
    b:enmity(pld)[1] = 9000; tick(); check(b:getCE(pld) == 9000, 'never lowered')
    b:enmity(dd)[1] = 20000; pld.far = 40; tick(); check(b:getCE(pld) == 9000, 'not from far away'); pld.far = nil
    b:enmity(dd)[1], b:enmity(dd)[2] = 30000, 5000; tick(); check(b:getCE(pld) == 30000 and b:getCE(dd) == 24000, 'at the top the others go down'); for _ = 1, 3 do tick() end
    check(b:getCE(pld) + b:getVE(pld) >= 1.19 * (b:getCE(dd) + b:getVE(dd)), 'ahead again')
    pld.hp = 0; check(R.tankOf(k.party) == dd, 'the Paladin is dead: the Warrior takes over')
    k.job = xi.job.PLD; pld.hp = 1000; check(R.tankOf(k.party) == k, 'you before a squad mate'); k.job = xi.job.DRK
    b.target = k; b:hurt(10); tick(3); R.leave(k); local line = logged[#logged]; check(line:find('left standing', 1, true) and line:find('On: Leader 100%', 1, true), 'leaving is written down: ' .. line)
    check(not R.run, 'and the run is over')
end
do  -- knocked out and off to the home point while the squad still stands: written down, and the next run is easier
    for _, dead in ipairs({ true, false }) do
        reset(); local k = squad(6); R.begin(k, false); local b = untilBoss(); b.target = k; b:hurt(10); tick(3)
        local was = k:getCharVar('[BossRush]Ease'); if dead then k.hp = 0; tick() end
        for _, m in ipairs(k.party) do m.zone = xi.zone.WINDURST_WOODS end; tick(20)
        check(not R.run, 'the run is over'); local line = logged[#logged]
        check(line:find('everyone went home', 1, true) and line:find('Boss at ', 1, true), 'written down: ' .. line)
        check(k:getCharVar('[BossRush]Ease') == was + (dead and 1 or 0), 'easier only after a loss, ' .. tostring(dead))
    end
end
do  -- no experience lost in a run, by anybody, and nothing left over after it
    local key = xi.mod.EXPERIENCE_RETAINED; check(key == 914, 'the modifier exists')
    for _, how in ipairs({ 'leave', 'home', 'wipe' }) do
        reset(); local k = squad(6); k.pm = { [key] = 5 }; R.begin(k, false); untilBoss(); tick(2)
        for _, m in ipairs(k.party) do check(m:getMod(key) == 100, how .. ': kept in full, ' .. m:getMod(key)) end
        if how == 'leave' then R.leave(k)
        elseif how == 'home' then k.zone = xi.zone.WINDURST_WOODS; tick(20)
        else for _, m in ipairs(k.party) do m.hp, m.accepts = 0, false end; tick(40) end
        check(not R.run, how .. ': over')
        for i, m in ipairs(k.party) do check(m:getMod(key) == (i == 1 and 5 or 0), how .. ': as before, ' .. m:getMod(key)) end
    end
end
do  -- the second chance: once a run, only while others stand, up with 75% and not weak
    reset(); local k = squad(6); R.begin(k, false); local b = untilBoss(); b.target = k; b:hurt(10); tick(2)
    k.hp, k.accepts = 0, false; tick(2); check(k.raise and said(k, 'Second chance!'), 'offered'); check(R.run.phase == 'fight', 'the fight goes on')
    k.raise, k.hp = false, 1; k.fx[xi.effect.WEAKNESS] = true; tick()
    check(k.hp == math.floor(k:getMaxHP() * 0.75) and not k.fx[xi.effect.WEAKNESS], 'up with 75% and strong: ' .. k.hp)
    k.fx[xi.effect.WEAKNESS] = true; tick(); check(not k.fx[xi.effect.WEAKNESS], 'also when the weakness lands late')
    k.hp = 0; tick(4); check(not k.raise and said(k, 'used up'), 'only once'); check(R.run.phase == 'fight', 'the squad fights on')
    for _, m in ipairs(k.party) do m.hp, m.accepts = 0, false end; tick(); check(R.run.phase == 'lost', 'all down is still a loss')
    reset(); k = squad(6); R.begin(k, false); untilBoss(); k.accepts = false; for _, m in ipairs(k.party) do m.hp, m.accepts = 0, false end
    tick(); check(not said(k, 'Second chance!') and R.run.phase == 'lost', 'not when everybody is down')
    reset(); k = squad(6); R.begin(k, false); untilBoss(); k.hp, k.accepts, k.raise = 0, false, true; tick(3); check(not said(k, 'Second chance!'), 'a healer was first: not used up')
    k.raise, k.hp = false, 50; tick(); check(k.hp == 50, 'and nothing on top'); k.hp = 0; tick(2); check(said(k, 'Second chance!'), 'still there for later')
end
do  -- a look at them
    reset(); local k, before = squad(1), #spawned; k.getZone = function() return zone end
    zone.getTypeMask = function() return xi.zoneType.CITY end; svars = {}
    local held; k.timer = function(_, ms, f) held = f end; cmd(k, 'look')
    if said(k, 'Only the owner') then k.getGMLevel = function() return 5 end; cmd(k, 'look') end
    check(#spawned == before + 6, 'six figures: ' .. (#spawned - before) .. ' ' .. tostring(k.said[#k.said]))
    for i = before + 1, #spawned do local m = spawned[i]; check(#m.name <= 15 and m.ghost and m.up and m.mm[xi.mobMod.NO_MOVE] == 1 and math.floor(m.t.entityFlags / 2) % 4 == m.t.modelSize, m.name .. ': harmless, size and flags agree') end
    if held then held() end; for i = before + 1, #spawned do check(not spawned[i].up, 'gone again') end
end
do  -- where they come out: beside you on level ground, never on a rock, whatever the map answers first
    reset(); local k, find = squad(6), zone.findClosestNavPoint
    zone.findClosestNavPoint = function(_, p) if p.x > R.arena.x then return { x = p.x, y = p.y - 4, z = p.z } end return p end
    R.begin(k, false); local b = untilBoss(); check(math.abs(b.y - R.arena.y) < 1.5 and b.x <= R.arena.x, 'not on top of a rock')
    zone.findClosestNavPoint = find; reset(); R.begin(squad(6), false); b = untilBoss(); check(b.x == R.arena.x + 16 and b.z == R.arena.z, 'in the open')
end
local duke = R.pool[#R.pool]; local _, full, dmg = R.strength(duke, 6, 75, true, 0); check(full == 12500 and dmg == 156, 'six at 75 is 100%')
local _, one = R.strength(duke, 1, 75, true, 0); check(one == 2500, 'alone 20%'); local _, _, nh = R.strength(duke, 6, 75, false, 0); check(nh == 124, 'no healer 80%'); local _, e = R.strength(duke, 6, 75, true, 9); check(e == 8750, 'at most 30% easier')
reset(); k = squad(6); k.slow = true; cmd(k, 'start'); tick(40); m = untilBoss(); local before = m:getMaxHP(); m:hurt(math.floor(m.hp / 2)); for _, q in ipairs(k.party) do q.zone = ARENA end
tick(); check(m:getMaxHP() > before and math.abs(m.hp / m:getMaxHP() - 0.5) < 0.01, 'late squad mates: it grows and keeps its percent')

-- 9 the shop, with every ID against the server's equipment table
local eq = {}
for l in io.lines(ROOT .. '/sql/item_equipment.sql') do for id, name, jobs in l:gmatch("%((%d+),'([^']*)',%d+,%d+,(%d+)") do eq[tonumber(id)] = { name = name, jobs = tonumber(jobs) } end end
check(#R.relics == 16, 'sixteen relics')
reset(); k = squad(1)
for _, r in ipairs(R.relics) do for st = 1, 4 do
    local a, b = r[st + 1], r[st + 2]; check(a and b and eq[a] and eq[b] and eq[a].jobs == eq[b].jobs, r[1] .. ' stage ' .. st .. ' is real')
    k.items, k.vars['[BossRush]Marks'] = { [a] = 1 }, 400; local o = R.offersFor(k); check(#o == 1 and o[1].cost == ({ 20, 50, 110, 170 })[st], r[1] .. ' price ' .. st)
    check(R.upgrade(k, o[1]) and k.items[a] == 0 and k.items[b] == 1 and k.vars['[BossRush]Marks'] == 400 - o[1].cost, r[1] .. ' upgrade ' .. st)
end end
local sets = 0
for job, set in pairs(R.armor) do
    sets = sets + 1; k.job, k.items, k.vars['[BossRush]Marks'] = job, {}, 95; local o, n = R.armorFor(k), set.ids and 5 or 6; check(#o == n, n .. ' pieces for job ' .. job)
    for _, x in ipairs(o) do check(set.ids or eq[x.item] and eq[x.item].jobs == 2 ^ (job - 1), x.name .. ' is for job ' .. job); check(R.buyArmor(k, x), 'buys ' .. x.name) end
    check((set.ids or k.vars['[BossRush]Marks'] == 0) and k.vars['[BossRush]Marks'] >= 0 and #R.armorFor(k) == 0, 'a set costs 95, and bought pieces are hidden')
end
check(sets == 22, 'all jobs')
-- failed purchases lose nothing
local r = R.relics[8]; local function try(what, f)
    k.items, k.worn, k.free, k.noAdd, k.noDel, k.vars = { [r[2]] = 1 }, {}, 5, nil, nil, { ['[BossRush]Marks'] = 100 }
    local o = R.offersFor(k)[1]; f(); local marks, nx = k.vars['[BossRush]Marks'], k.items[r[3]] or 0
    check(not R.upgrade(k, o) and k.vars['[BossRush]Marks'] == marks and (k.items[r[2]] or 0) == (what == 'gone' and 0 or 1) and (k.items[r[3]] or 0) == nx, 'refused, nothing lost: ' .. what)
end
try('poor', function() k.vars['[BossRush]Marks'] = 19 end); try('worn', function() k.worn[0] = r[2] end); try('full bags', function() k.free = 0 end); try('Switchstix', function() k.vars.RELIC_IN_PROGRESS = 1 end)
try('has next', function() k.items[r[3]] = 1 end); try('cannot add', function() k.noAdd = true end); try('cannot take', function() k.noDel = r[2] end); try('gone', function() k.items[r[2]] = 0 end)
k.job, k.items, k.free, k.noAdd, k.vars = 8, {}, 5, true, { ['[BossRush]Marks'] = 100 }; check(not R.buyArmor(k, R.armorFor(k)[1]) and k.vars['[BossRush]Marks'] == 100, 'armor that cannot be given costs nothing')

-- 10 settings and menus
reset(); k = squad(1); cmd(k, 'settings'); check(menuPick(k, 'Boss strength') and menuPick(k, 'brutal'), 'the menu picks'); check(R.chosen('strength') == 'brutal', 'brutal'); local _, bh = R.strength(duke, 6, 75, true, 0); check(bh == 17500, '140%')
menuPick(k, 'Relic grind'); menuPick(k, 'casual'); check(R.costs()[4] == 100, 'casual prices')
assert(loadfile(FILE))(); R.rivalChance = 0; R.settings.screenBars = true; check(R.chosen('strength') == 'brutal' and R.chosen('grind') == 'casual', 'kept after a restart'); menuPick(k, 'Boss strength'); menuPick(k, 'As in the file'); check(R.chosen('strength') == 'standard', 'back to the file')
xi.coop = { isGuest = function() return true end }; k.menu = nil; cmd(k, 'settings'); check(k.menu == nil and said(k, 'Only the owner'), 'a visitor cannot'); xi.coop = nil
for _, w in ipairs({ '', 'shop', 'armor', 'marks' }) do cmd(k, w) end
for _, l in ipairs(logged) do check(not l:find('[boss_rush]', 1, true) or l:find('upgraded') or l:find('bought') or l:find('fight: '), 'log: ' .. l) end

-- 11 practice: one boss, no marks, no clear, not easier after a loss; a normal run is unchanged by it
do
    for _, b in ipairs(R.pool) do for _, hard in ipairs({ false, true }) do
        reset(); local p = squad(6); local marks0 = p:getCharVar('[BossRush]Marks')
        cmd(p, 'practice'); check(menuPick(p, b.tier == 'opener' and 'Openers' or b.tier == 'champion' and 'Champions' or 'The last boss'), 'tier menu')
        check(menuPick(p, b.name) and menuPick(p, hard and 'Heroic' or 'Normal'), 'pick ' .. b.name)
        check(R.run and #R.run.bosses == 1 and R.run.practice and R.lastRun == nil, 'one boss, the draw is untouched')
        local m = untilBoss(); check(m and m.name == b.name, 'the boss picked'); check(#R.run.fight.plan == #R.planFor(hard and R.harden(b) or b), 'its tricks')
        xi.lifeStats = { bossRush = function() check(false, 'practice is not counted') end }
        m:hurt(m.hp); tick(); check(R.run.phase == 'done' and p:getCharVar('[BossRush]Marks') == marks0 and p:getCharVar('[BossRush]Clears') == 0, 'no marks, no clear'); tick(12); check(not R.run and p.zone == xi.zone.RULUDE_GARDENS, 'sent home')
        xi.lifeStats = nil
    end end
    reset(); local p = squad(6); R.begin(p, false, R.pool[1]); untilBoss(); for _, q in ipairs(p.party) do q.hp = 0; q.accepts = false end; tick()
    check(p:getCharVar('[BossRush]Ease') == 0 and said(p, 'only practice'), 'a practice loss does not ease'); 
    reset(); p = squad(6); cmd(p, 'start'); check(#R.run.bosses == 5 and not R.run.practice, 'a real run has five')
end
for _, l in ipairs(logged) do check(not l:find('[boss_rush]', 1, true) or l:find('upgraded') or l:find('bought') or l:find('fight: '), 'log: ' .. l) end
-- 12 blessings, grades and the report
do
    local mod = xi.mod
    local function total(p) local t = 0; for _, v in pairs(p.pm or {}) do t = t + math.abs(v) end return t end
    for n, b in ipairs(R.blessings) do
        check(#b.name <= 14 and (b.mods or b.again or b.opening), b.name); for word in pairs(b.mods or {}) do check(mod[word], b.name .. ' stat ' .. word) end
        reset(); local p = squad(6); cmd(p, 'start'); untilBoss():hurt(1e6); tick(); check(R.run.phase == 'rest' and p.menu.title == 'Pick a blessing' and #p.menu.options == 4 and p.menu.options[4][1] == 'None', 'three and none'); check(p.shown and p.shown.countdown == 25 and p.shown.bars[1].title == 'Boss 2 of 5' and p.shown.bars[2].title == R.run.bosses[2].name, 'the next boss on the screen')
        local had = p:getMod(mod.EXPERIENCE_RETAINED); check(R.takeBlessing(p, 2, n), 'takes ' .. b.name); check(#b.short <= 16 and p.shown.bars[3].title == b.name and p.shown.bars[4].title == b.short, 'on the screen: ' .. b.name); check(p.ls[#p.ls]:find('Blessing picked, ' .. b.name, 1, true) and p.ls[#p.ls - 1]:find('Next: ', 1, true), 'in the linkshell color'); tick(3)
        for _, q in ipairs(p.party) do for word, v in pairs(b.mods or {}) do check(q:getMod(mod[word]) == v, b.name .. ' once on ' .. q.name) end end
        check(not R.takeBlessing(p, 2, n), 'one a round'); local first = {}
        for i = 2, 5 do untilBoss():hurt(1e6); tick(); if i < 5 then for _, o in ipairs(p.menu.options) do check(o[1]:sub(1, #b.name) ~= b.name, 'not offered again') end end end
        check(R.run.phase == 'done' and p.vars['[BossRush]Marks'] == 11 and not said(p, 'No blessings all run'), 'no clean marks with a blessing'); tick(12)
        check(not R.run and not p.shown, 'over'); for _, q in ipairs(p.party) do check(total(q) == 0, b.name .. ' is off again: ' .. q.name) end
    end
    -- too late, and leaving early takes them off
    reset(); local p = squad(6); cmd(p, 'start'); untilBoss():hurt(1e6); tick(); local menu = p.menu; untilBoss(); menu.options[1][2](p); check(said(p, 'Too late') and #R.run.blessed == 0, 'too late: none')
    boss():hurt(1e6); tick(); R.takeBlessing(p, 3, 4); check(p:getMod(mod.HPP) == 5, 'Vigor'); cmd(p, 'leave'); check(not R.run and not p.shown, 'left'); for _, q in ipairs(p.party) do check(total(q) == 0, 'off after leaving') end
    check(R.reports[p.id] and #R.reports[p.id] == 4, 'a report of two fights'); p.said = {}; cmd(p, 'report'); check(said(p, 'Not cleared') and not said(p, 'Leader') and not said(p, 'Mate'), 'no names')
    -- a mate called again has a new body
    reset(); p = squad(6); cmd(p, 'start'); untilBoss():hurt(1e6); tick(); R.takeBlessing(p, 2, 1); p.party[3].pm, p.party[3].lv = {}, {}; tick(); check(p.party[3]:getMod(mod.DMG) == -300, 'a new body is blessed too')
    -- practice has none
    reset(); p = squad(6); R.begin(p, false, R.pool[1]); untilBoss(); p.menu = nil; boss():hurt(1e6); tick(); check(not p.menu and R.run.phase == 'done', 'practice: no blessings'); tick(12); p.said = {}; cmd(p, 'report'); check(said(p, 'Normal practice') and not said(p, 'Grade'), 'practice report')
    -- two players: the one who started picks
    reset(); p = squad(3); local q = new('Friend', xi.job.WHM); q.party = p.party; p.party[4] = q; local wait, instant = {}, E.timer; E.timer = function(self, _, f) wait[#wait + 1] = { self, f } end; cmd(p, 'start'); E.timer = instant; for _, w in ipairs(wait) do w[2](w[1]) end; check(R.run.humans[q.id] and q.zone == ARENA, 'both came'); untilBoss():hurt(1e6); tick(); check(p.menu and not q.menu and said(q, 'Leader picks the blessing'), 'the leader picks')
    p.offline = true; q.menu = nil; untilBoss():hurt(1e6); tick(); check(q.menu and q.menu.title == 'Pick a blessing', 'the other one does when the leader is gone'); p.offline = nil
    -- Keen Eye: 7 percent breaks it; Last Breath: twice
    reset(); p = squad(6); cmd(p, 'start'); check(R.breakAt('charge') == 0.10, 'ten percent'); untilBoss():hurt(1e6); tick(); R.takeBlessing(p, 2, 10); check(math.abs(R.breakAt('charge') - 0.08) < 1e-9 and math.abs(R.breakAt('prayer') - 0.08) < 1e-9, 'eight'); R.run = nil; check(R.breakAt('charge') == 0.10, 'only that run')
    reset(); p = squad(6); cmd(p, 'start'); untilBoss():hurt(1e6); tick(); R.takeBlessing(p, 2, 9); untilBoss(); local ups = 0
    for _ = 1, 3 do p.hp = 0; tick(4); if p.hp > 0 then ups = ups + 1 end; tick(8) end; check(ups == 2, 'back twice, not three times: ' .. ups)
    -- grades
    local function grade(falls, time, hard) return R.grades[R.gradeOf({ bosses = { { tier = 'opener' }, { tier = 'opener' }, { tier = 'champion' }, { tier = 'champion' }, { tier = 'final' } }, falls = falls, time = time, isHard = hard })].name end
    reset(); check(grade(0, 590) == 'S' and grade(0, 591) == 'A' and grade(1, 100) == 'A' and grade(0, 738) == 'B' and grade(3, 100) == 'B' and grade(4, 100) == 'C' and grade(0, 760, true) == 'S', 'grades')
    svars['[BossRush]Strength'] = 1; check(grade(0, 500) == 'A', 'weaker bosses, less time'); svars = {}
    -- falls are counted once each, the best grade is kept
    reset(); p = squad(6); cmd(p, 'start'); local m = untilBoss(); p.party[2].hp, p.party[2].accepts = 0, false; tick(5); p.party[2].hp = 1200; tick(2); p.party[2].hp = 0; tick(2); p.party[2].hp = 1200; m:hurt(1e6); tick(); check(R.run.falls == 2, 'two falls: ' .. R.run.falls)
    for _ = 2, 5 do untilBoss():hurt(1e6); tick() end; check(said(p, 'Grade B!') and said(p, '2 falls') and p.vars['[BossRush]Best'] == 2 and p.vars['[BossRush]Marks'] == 12, 'grade B'); p.said = {}; cmd(p, 'marks'); check(said(p, 'Best grade: Normal B, Heroic none yet, Mythic none yet.'), 'told')
    tick(12); p.said = {}; cmd(p, 'report'); check(said(p, 'Boss Rush ' .. R.VERSION .. ', Normal, strength standard') and said(p, 'DRK75 WHM75 PLD75') and said(p, 'Grade B') and said(p, 'Falls: 2') and #p.said == 7, 'the report'); for _, l in ipairs(p.said) do check(#l <= 150, 'fits the chat: ' .. #l) end
    local fresh = new('Fresh', 1); cmd(fresh, 'report'); check(said(fresh, 'No run to report yet'), 'nothing to report')
    -- the approved bosses are as they were
    local want = { ['Warlord Gashbuk'] = { 17000, 140 }, ['Mourning Ossric'] = { 15000, 125 }, ['Blastix Bigfuse'] = { 20000, 135 }, Thunderhoof = { 22000, 130 }, ['Duke Malvorath'] = { 25000, 130 } }
    for _, b in ipairs(R.pool) do local w = want[b.name]; if w then check(b.hp == w[1] and b.damage == w[2], b.name .. ' untouched') end end
end
for _, l in ipairs(logged) do check(not l:find('[boss_rush]', 1, true) or l:find('upgraded') or l:find('bought') or l:find('fight: '), 'log: ' .. l) end
-- the Duke's own Hard numbers; everybody else keeps the usual ones, and Normal stays
for _, b in ipairs(R.pool) do
    local h, own = R.harden(b), b.name == 'Duke Malvorath'
    check(math.abs(h.hp - b.hp * (own and 1.2 or 1.3)) < 1 and math.abs(h.damage - b.damage * (own and 1.1 or 1.2)) < 1 and h.helperHit == (own and 0.35 or nil) and not b.helperHit, 'hard: ' .. b.name)
end
do local seen = {}; for _, l in ipairs(logged) do for _, w in ipairs({ 'wind-up stunned at', 'wind-up broken by damage at', 'wind-up not stopped at', 'fell at', 'helpers at', '. Heroic. Events', '. Normal. Events' }) do if l:find(w, 1, true) then seen[w] = true end end end
    for _, w in ipairs({ 'wind-up not stopped at', 'helpers at', 'fell at', '. Heroic. Events', '. Normal. Events' }) do check(seen[w], 'in the log: ' .. w) end end
-- the way it comes: the timer only, and it goes when there is nothing to count
do R.settings.screenBars = false; local k = squad(6); R.begin(k, false); local b = untilBoss(); check(not k.shown, 'no timer while it waits'); b:hurt(1e6); tick(); check(k.shown and k.shown.countdown and k.shown.countdown <= 25, 'the rest is counted')
    tick(20); check(not k.shown or R.run.phase ~= 'fight' or k.shown.countdown, 'then gone'); cmd(k, 'leave'); check(not k.shown, 'nothing left'); R.settings.screenBars = true; reset() end
-- the marks settings: double pay, and the first full clear on each job
do local set = R.settings; local M, JV = '[BossRush]Marks', '[BossRush]Jobs'
    local function clear(p, hard, bless) R.begin(p, hard); for n = 1, 5 do untilBoss():hurt(1e6); tick(); if n == 1 and bless then R.takeBlessing(p, 2, 1) end end tick(15) end
    local function run1(job, hard, times, first, had) reset(); set.payTimes, set.firstJob = times, first; local p = squad(6); p.job = job; p.vars[JV] = had; for _, q in ipairs(p.party) do q.said = {} end clear(p, hard, true); return p end
    local p = run1(7, true, 1, 0); check(p.vars[M] == 22 and not p.vars[JV] and not said(p, 'first full clear'), 'as it comes: nothing new ' .. p.vars[M])
    p = run1(7, true, 2, 60); check(p.vars[M] == 44 + 60 and p.vars[JV] == 128 and said(p, 'Your first full clear as PLD: 60 more marks'), 'double and the bonus ' .. p.vars[M])
    p = run1(7, true, 2, 60, 128); check(p.vars[M] == 44 and p.vars[JV] == 128, 'once a job ' .. p.vars[M]); p = run1(20, false, 2, 60, 128); check(p.vars[M] == 22 + 60 and p.vars[JV] == 128 + 2 ^ 20, 'another job, Normal ' .. p.vars[M])
    p = run1(7, false, 1.5, 0); check(p.vars[M] == math.floor(p.vars[M]) and p.vars[M] >= 16, 'whole marks ' .. p.vars[M])
    set.payTimes, set.firstJob = 2, 60; p.vars[JV] = 128; cmd(p, 'marks'); check(said(p, 'still open: WAR MNK WHM BLM RDM THF DRK'), 'what is left'); p.vars[JV] = 2 ^ 21 - 2; cmd(p, 'marks'); check(said(p, 'on every job!'), 'all done')
    R.startMenu(p); check(p.menu.options[1][1] == 'Normal (20 marks)' and p.menu.options[2][1] == 'Heroic (40 marks)' and p.menu.options[3][1] == 'Mythic (clear Heroic first)', 'the menu says so: ' .. p.menu.options[1][1] .. ', ' .. p.menu.options[2][1] .. ', ' .. p.menu.options[3][1])
    reset(); p = squad(6); p.job = 7; R.practiceMenu(p); R.begin(p, true, R.pool[1]); untilBoss():hurt(1e6); tick(); check(not p.vars[M] and not p.vars[JV], 'practice pays nothing'); tick(15)
    k.items, k.vars = {}, { [M] = 95 }; k.job = 8; check(R.armorFor(k)[1].cost == 15, 'prices stay'); set.payTimes, set.firstJob = 1, 0; reset() end
-- 13 rival squads
do
    local mod, F, S = xi.mod, R.rivals[1], xi.magic.spell
    local parts = 0; for _, k in ipairs(F.squad) do parts = parts + k.part; check(#k.name <= 15 and R.might[k.tier] and #R.dress(k) == 42, k.name) end check(math.abs(parts - 1) < 1e-9 and #F.name <= 15, 'the shares make one')
    for _, id in ipairs({ 248, 249, 252 }) do check(known[id], 'move ' .. id) end; check(lists[115], 'the list of moves')
    for _, n in ipairs({ 'FIRE_II', 'BLIZZARD_II', 'THUNDER_II', 'FIRAGA', 'FIRE_III', 'BLIZZARD_III', 'THUNDER_III', 'FIRAGA_II', 'BLIZZAGA_II', 'CURE_III' }) do check(S[n], 'spell ' .. n) end
    local function foes() local o = {}; for _, f in ipairs(R.run.fight.foes) do o[f.kind.job] = mobs[f.id] end return o end
    local function start(n, hard) reset(); for i in ipairs(spawned) do spawned[i] = nil end; for i = #spawned, 1, -1 do spawned[i] = nil end; local p = squad(n); check(R.begin(p, hard, F), 'begins'); local c = 0; while not R.run.fight do tick(); c = c + 1; assert(c < 100) end return p, foes(), R.run.fight end
    local function standing() local c = 0; for _, m in ipairs(spawned) do if m.up then c = c + 1 end end return c end
    -- strength, waiting, waking
    for _, n in ipairs({ 1, 3, 6 }) do for _, hard in ipairs({ false, true }) do
        local p, f, fight = start(n, hard); local what = 'rivals x' .. n .. (hard and ' hard' or ''); local _, hp, dmg = R.strength(R.run.bosses[1], n, 75, n > 1, 0); local all = 0
        for _, k in ipairs(F.squad) do local m = f[k.job]; all = all + m:getMaxHP(); check(m.mm[xi.mobMod.BASE_DAMAGE_MULTIPLIER] == math.floor(dmg * k.hit) and m.mm[xi.mobMod.NO_AGGRO] == 1 and m.side == xi.allegiance.MOB, what .. ' ' .. k.name) end
        check(math.abs(all - hp) <= 4, what .. ': HP together'); check(f.BLM.mm[xi.mobMod.NO_SPELL_COST] == 1 and f.BLM.mods[mod.MACC] > 0 and not f.PLD.mods[mod.MACC], what .. ': mages')
        tick(20); check(not fight.awake and not f.BLM.casts, what .. ': they wait'); f.THF:hurt(1); tick(); check(fight.awake, what .. ': awake'); check(#p.shown.bars == 4 and not p.shown.countdown, what .. ': four on the screen'); do local before = p.shows; tick(); check(p.shows - before <= 1, 'not sent for nothing') end; for _, m in pairs(f) do check(m.target and m.mm[xi.mobMod.NO_AGGRO] == 0, what .. ': all come') end
        for _, j in ipairs({ 'WHM', 'BLM', 'THF', 'PLD' }) do check(R.run.phase == 'fight', what .. ': not over yet'); f[j]:hurt(1e6); tick() end
        check(R.run.phase == 'done', what .. ': all down'); check(standing() == 0, what .. ': nobody left standing'); tick(12); check(not R.run and p.zone ~= ARENA, what .. ': home')
    end end
    -- (2026-12-26, live) no HP left, and the clock looks before the game says "dead": it counts, once, and nobody comes back
    for _, last in ipairs({ 'BLM', 'PLD' }) do
        local p, f, fight = start(6); f.THF:hurt(1); tick(); local before = #spawned
        for _, j in ipairs({ 'WHM', 'THF', 'PLD', 'BLM' }) do if j ~= last then f[j].hp = 0; tick(); f[j]:hurt(1) end end
        check(#fight.order == 3 and R.run.phase == 'fight', 'three down, each once'); f[last].hp = 0; tick(); f[last]:hurt(1); tick()
        check(R.run.phase == 'done' and #fight.order == 4 and #spawned == before, 'late word of a death: won, and nobody brought back'); tick(12); check(not R.run, 'late word: home')
    end
    -- the knight's guard, and its end
    local p, f, fight = start(6); f.PLD:hurt(1); tick(2); check(f.WHM.mods[mod.DMG] == -2500 and f.THF.mods[mod.DMG] == -2500 and f.PLD.mods[mod.DMG] == 0, 'guarded'); f.PLD.fx[xi.effect.STUN] = true; tick(); check(f.WHM.mods[mod.DMG] == 0, 'not while stunned'); f.PLD.fx = {}; tick(); f.PLD:hurt(1e6); tick(); check(f.WHM.mods[mod.DMG] == 0, 'gone with it')
    -- cures: only the hurt, only when it lands, not when silenced; silence and sleep end
    p, f, fight = start(6); f.PLD:hurt(1); tick(8); check(fight.counts.cures == 0, 'nothing to cure'); f.PLD:hurt(math.floor(f.PLD.maxhp * 0.5)); local h = f.PLD.hp; f.WHM.fizzle = true; tick(8); check(f.WHM.signed, 'a cure: the sign for stun or silence'); check(fight.counts.cures >= 1 and f.PLD.hp == h, 'an interrupted cure heals nothing')
    f.WHM.fizzle = nil; tick(8); check(fight.counts.cured >= 1 and f.PLD.hp > h, 'cured'); check(f.PLD.hp - h == math.floor(f.PLD.maxhp * R.rivalRules.cure.heal) * fight.counts.cured, 'the same each'); check(f.WHM.casts[1][1] == S.CURE_III and f.WHM.casts[1][2] == f.PLD, 'the weakest')
    f.WHM.fx[xi.effect.SILENCE] = true; local c = fight.counts.cures; tick(6); check(fight.counts.cures == c, 'silenced'); tick(4); check(not f.WHM.fx[xi.effect.SILENCE], 'not for ever'); f.BLM.fx[xi.effect.LULLABY] = true; tick(9); check(not f.BLM.fx[xi.effect.LULLABY], 'awake again')
    -- spells: every third at everybody
    p, f, fight = start(6); f.PLD:hurt(1); tick(40); local cs = f.BLM.casts; check(#cs >= 4, 'spells: ' .. #cs); check((cs[3][1] == S.FIRAGA_II or cs[3][1] == S.BLIZZAGA_II) and cs[1][1] ~= S.FIRAGA_II and cs[1][1] ~= S.BLIZZAGA_II, 'the third is for all')
    -- the thief: goes for somebody else, comes back, a stun ends it, the tank gets it again
    p, f, fight = start(6); f.PLD:hurt(1); local n = 0; while fight.counts.dives == 0 do tick(); n = n + 1; assert(n < 60, 'no dive') end
    check(f.THF.fx[xi.effect.COMMITMENT], 'a dive: the sign for the stuns')
    local foe = fight.foes[4]; local tank = R.tankOf(p.party); check(foe.dive and foe.dive.prey ~= tank and f.THF:getCE(foe.dive.prey) > f.THF:getCE(tank) + f.THF:getVE(tank), 'off the tank'); local prey = foe.dive.prey; tick(5); check(not foe.dive, 'back'); tick(3); check(f.THF:getCE(tank) + f.THF:getVE(tank) > f.THF:getCE(prey) + f.THF:getVE(prey), 'on the tank again')
    while not foe.dive do tick() end; f.THF:gain(xi.effect.STUN); f.THF.fx = {}; tick(); check(not foe.dive, 'a stun ends it'); while not foe.dive do tick() end; tick(9); check(not foe.dive and not f.THF.fx[xi.effect.COMMITMENT], 'the sign goes with the dive')
    -- the last one
    f.PLD:hurt(1e6); f.WHM:hurt(1e6); f.BLM:hurt(1e6); tick(); check(f.THF.mods[mod.HASTE_ABILITY] == 2500 and said(p, 'Only Sable is left, at '), 'the last one'); check(p.shown.bars[#p.shown.bars].title == 'Sable' and not p.titles.nobody, 'on the screen'); check(not said(p, 'Not over yet'), 'not at once'); tick(12); check(said(p, 'Not over yet: Sable is still standing, at '), 'named again'); f.THF:hurt(1e6); tick(); check(R.run.phase == 'done' and not p.shown, 'gone from the screen')
    -- Hard: one raise, which can be broken
    for _, how in ipairs({ 'done', 'stun', 'hurt', 'dead', 'never' }) do
        p, f, fight = start(6, how ~= 'never'); f.PLD:hurt(1); tick(); f.THF:hurt(1e6); f.WHM.fizzle = true; tick(5); check(not fight.raise, 'not right away'); tick(4); check((fight.raise ~= nil) == (how ~= 'never'), 'raise: ' .. how); if fight.raise then check(f.WHM.fx[xi.effect.COMMITMENT] and f.WHM.fx[xi.effect.DEDICATION], 'a raise: both signs') end
        if how == 'stun' then f.WHM:gain(xi.effect.STUN); f.WHM.fx = {} elseif how == 'hurt' then f.WHM:hurt(math.ceil(f.WHM.maxhp * 0.11)) elseif how == 'dead' then f.WHM:hurt(1e6) end
        tick(6); local back = foes().THF; check((fight.counts.raises == 1) == (how == 'done'), 'raised: ' .. how); if how == 'done' then check(back ~= f.THF and back.up and math.abs(back:getHPP() - 40) <= 1 and back.target, 'back at 40%'); back:hurt(1e6); tick(20); check(fight.counts.raises == 1 and not fight.raise, 'only once') end
        for _, m in pairs(foes()) do if m.up then m:hurt(1e6) end end tick(); check(R.run.phase == 'done' and standing() == 0, 'over: ' .. how)
    end
    -- a wipe, leaving, one that vanishes, somebody who comes late, no mob at all
    p, f = start(6); f.PLD:hurt(1); tick(3); for _, q in ipairs(p.party) do q.hp, q.accepts = 0, false end; tick(); check(R.run.phase == 'lost' and standing() == 0, 'a wipe clears them')
    p, f = start(6); f.PLD:hurt(1); tick(3); cmd(p, 'leave'); check(not R.run and standing() == 0, 'leaving clears them')
    p, f, fight = start(6); f.PLD:hurt(1); f.BLM:hurt(math.floor(f.BLM.maxhp / 2)); f.BLM.fizzle = true; tick(); f.BLM.up = false; tick(); local again = foes().BLM; check(again ~= f.BLM and again.up and again:getHPP() < 70 and #fight.order == 0, 'one that vanished is back, with its HP')
    p = nil; reset(); p = squad(6); for i = 4, 6 do p.party[i].zone = 1 end; R.begin(p, false, F); for i = 4, 6 do p.party[i].zone = 1 end; local w = 0; while not R.run.fight do tick(); w = w + 1; assert(w < 100) end; f = foes(); local small = f.PLD.maxhp; f.PLD:hurt(math.floor(small / 2)); tick(); for i = 4, 6 do p.party[i].zone = ARENA end; tick(); check(f.PLD.maxhp > small and f.PLD:getHPP() >= 48 and f.PLD:getHPP() <= 68, 'they grow with the squad')
    reset(); p = squad(6); R.begin(p, false, F); noMobs = true; tick(40); check(not R.run and said(p, 'could not appear'), 'no mobs: the run ends'); noMobs = nil
    -- the draw: about a quarter of the runs, one champion's place, never twice in a row; the menu; a whole run pays the same
    reset(); R.rivalChance = 1; local a = R.drawBosses(); local b = R.drawBosses(); local function has(l) local c = 0; for i, x in ipairs(l) do if x.squad then c = c + 1; check(i == 3 or i == 4, 'a champion\'s place') end end return c end; check(#a == 5 and has(a) == 1 and has(b) == 0, 'not twice in a row')
    R.rivalChance = CHANCE; local met = 0; for _ = 1, 2000 do R.lastRun = nil; met = met + has(R.drawBosses()) end; check(CHANCE == 0.25 and met > 400 and met < 600, 'one in four: ' .. met)
    reset(); p = squad(6); cmd(p, 'practice'); check(menuPick(p, 'A rival squad') and menuPick(p, 'Heroic') and R.run.practice and R.run.isHard and R.run.bosses[1].squad, 'the practice menu')
    reset(); R.rivalChance = 1; p = squad(6); cmd(p, 'start'); for _ = 1, 5 do local w = 0; while not R.run.fight do tick(); w = w + 1; assert(w < 100) end; if R.run.fight.foes then for _, m in pairs(foes()) do m:hurt(1e6) end else boss():hurt(1e6) end; tick() end; check(R.run.phase == 'done' and p.vars['[BossRush]Marks'] == 13 and said(p, 'Raven Company falls! +2'), 'the same marks'); tick(12); p.said = {}; cmd(p, 'report'); check(said(p, 'Raven Company: beaten'), 'in the report'); R.rivalChance = 0
    local rl = 0; for _, l in ipairs(logged) do if l:find('[boss_rush] rivals: ', 1, true) then rl = rl + 1 end end; check(rl > 10, 'in the log')
end
for _, l in ipairs(logged) do check(not l:find('[boss_rush]', 1, true) or l:find('upgraded') or l:find('bought') or l:find('fight: ') or l:find('rivals: '), 'log: ' .. l) end
-- 14 the three difficulties (0.18.0)
do
    R.rivalChance = 0; local V = { C = '[BossRush]Clears', H = '[BossRush]BestHard', M = '[BossRush]BestMythic', K = '[BossRush]Marks' }
    -- Normal has none of it
    for _, b in ipairs(R.pool) do for _, one in ipairs(R.planFor(b)) do check(not ({ phase = 1, call = 1, stand = 1 })[one.name], b.name .. ': Normal stays') end
        check(b.phase and #b.phase.title <= 16 and (not b.phase.later or #b.phase.later.title <= 16) and (b.phase.last == nil) == (b.phase.later == nil), b.name .. ': its phase')
        for tier = 2, 3 do local c, n = R.harden(b, tier), {}; for _, o in ipairs(R.planFor(c)) do n[o.name] = (n[o.name] or 0) + 1 end; check(n.phase == 1 and n.stand == 1 and n.call == tier - 1, b.name .. ': plan on ' .. R.modes[tier]); check(#c.tricks == #b.tricks + tier - 1, b.name .. ': tricks on ' .. R.modes[tier]) end end
    -- what opens when
    reset(); local p = squad(6); cmd(p, 'heroic'); check(not R.run and said(p, 'Heroic opens after a full clear on Normal'), 'heroic is shut'); cmd(p, 'mythic'); check(not R.run and said(p, 'Mythic opens after a full clear on Heroic'), 'mythic is shut')
    R.settings.allTiers = true; check(R.isOpen(p, 3), 'the owner can open all'); R.settings.allTiers = false
    p.vars[V.H] = 2; check(R.isOpen(p, 3), 'an old Hard clear opens Mythic'); p.vars[V.H] = nil
    local function clear(word) p.said = {}; cmd(p, word); check(R.run, word .. ' starts'); local n = 0; while R.run and R.run.phase ~= 'done' do local m = untilBoss(); m:hurt(1e6); tick(); n = n + 1; assert(n < 12) end; tick(15) end
    clear('start'); check(said(p, 'Heroic is open for you now!') and p.vars[V.K] == 13, 'Normal opens Heroic'); local had = p.vars[V.K]
    clear('heroic'); check(said(p, 'Mythic is open for you now!') and p.vars[V.K] - had == 26, 'Heroic opens Mythic'); had = p.vars[V.K]
    clear('mythic'); check(p.vars[V.M] and p.vars[V.K] - had >= 35 and p.vars[V.K] == math.floor(p.vars[V.K]), 'Mythic pays: ' .. p.vars[V.K] - had); p.said = {}; cmd(p, 'report'); check(said(p, ', Mythic, strength'), 'in the report')
    -- two at once: together, either first, one report line, the other fights on, a wipe takes both
    for _, first in ipairs({ 'lead', 'twin' }) do
        reset(); p = squad(6); p.vars[V.H] = 1; cmd(p, 'mythic'); check(#R.run.bosses == 4 and R.run.bosses[1].twin, 'four fights'); untilBoss(); local f = R.run.fight; local a, b = mobs[f.id], mobs[f.twin.id]
        check(a.up and b.up and a ~= b and said(p, 'at its side!'), 'both stand'); a:hurt(1); tick(); check(a.target and b.target, 'both come'); (first == 'lead' and a or b):hurt(1e6); tick(2)
        local left = first == 'lead' and b or a; check(R.run.phase == 'fight' and mobs[R.run.fight.id] == left and left.up and said(p, 'fights on alone'), 'one left: ' .. first); check(left.mods[xi.mod.HASTE_ABILITY] == R.pair.alone, 'and faster'); left:hurt(1e6); tick(); check(R.run.phase == 'rest' and #R.run.log == 1 and R.run.log[1].name:find(' and ', 1, true), 'both down')
    end
    reset(); p = squad(6); p.vars[V.H] = 1; cmd(p, 'mythic'); untilBoss(); local f = R.run.fight; local a, b = mobs[f.id], mobs[f.twin.id]; a:hurt(1); tick(); for _, q in ipairs(p.party) do q.hp, q.accepts = 0, false end; tick(); check(R.run.phase == 'lost' and not a.up and not b.up, 'a wipe clears both')
    reset(); p = squad(6); p.vars[V.H] = 1; cmd(p, 'mythic'); untilBoss(); f = R.run.fight; a, b = mobs[f.id], mobs[f.twin.id]; cmd(p, 'leave'); check(not a.up and not b.up, 'leaving clears both')
    -- the call: off the tank and softer, back again; a stun or a hard hit ends it; not for one alone
    local function lone(name, tier, n) reset(); for i = #spawned, 1, -1 do spawned[i] = nil end; local q = squad(n or 6); local x; for _, o in ipairs(R.pool) do if o.name == name then x = o end end; R.begin(q, tier, x); local m = untilBoss(); m:hurt(1); tick(); return q, m, R.run.fight, R.run.bosses[1] end
    for _, how in ipairs({ 'time', 'stun', 'hit' }) do
        local q, m, fight, x = lone('Brokk Mudfist', 2); fight.plan = { { name = 'call', at = 100 } }; local key = xi.mobMod.BASE_DAMAGE_MULTIPLIER; local full = m.mm[key]; tick()
        check(fight.call and m.target == fight.call.prey and m.target:getMainJob() ~= xi.job.PLD and m.mm[key] == math.floor(full * R.call.soft), 'the call: ' .. how)
        if how == 'stun' then m:gain(xi.effect.STUN); m.fx = {}; tick() elseif how == 'hit' then m:hurt(math.ceil(m.maxhp * 0.07)); tick() else tick(4) end
        check(not fight.call and m.mm[key] == full and said(q, how == 'time' and 'turns back to your tank' or 'You broke it off!'), 'the call is over: ' .. how)
    end
    do local q, m, fight = lone('Brokk Mudfist', 2, 1); fight.plan = { { name = 'call', at = 100 } }; tick(); check(not fight.call, 'not for one alone') end
    -- the last stand stops growing
    do local q, m, fight = lone('Brokk Mudfist', 2); fight.plan = { { name = 'stand', at = 100 } }; tick(30); check(fight.stand.times == R.stand.times and m.mods[xi.mod.HASTE_ABILITY] == R.stand.haste * R.stand.times and m.mods[xi.mod.ATTP] == R.stand.attack * R.stand.times, 'the last stand has an end') end
    -- phases: Skarnwing flies and comes down
    do local q, m, fight = lone('Skarnwing', 2); fight.plan = { { name = 'phase', at = 100 } }; tick(); check(m.mods[xi.mod.UDMGPHYS] == -2500 and m.mods[xi.mod.UDMGMAGIC] == 2500, 'in the air'); tick(11); check(m.mods[xi.mod.UDMGPHYS] == 1500 and m.mods[xi.mod.UDMGMAGIC] == 0, 'down again') end
    -- two at once on Mythic only, and never two that need a stun
    for tier = 2, 3 do local q, m, fight = lone('Brokk Mudfist', tier); fight.plan = { { name = 'charge', at = 100 }, { name = 'flurry', at = 100 }, { name = 'prayer', at = 100 } }; tick(2); check((fight.flurry ~= nil) == (tier == 3) and fight.charge and not fight.prayer, 'on top of each other: ' .. R.modes[tier]) end
    -- (0.18.2) Mythic champions: under the full increase, over Heroic; openers and Heroic as they were; the Duke hits at least about as hard
    do
        local duke, near = nil, function(a, b) return math.abs(a - b) < 0.01 end
        for _, x in ipairs(R.pool) do if x.tier == 'final' then duke = R.harden(x, 3) end end
        for _, x in ipairs(R.pool) do
            local h, my = R.harden(x, 2), R.harden(x, 3)
            check(my.damage > h.damage and my.hp >= h.hp and my.levels > h.levels, x.name .. ' is harder on Mythic than on Heroic')
            if x.tier == 'champion' then check(near(my.damage, x.damage * 1.4 * 0.88) and near(my.hp, x.hp * 1.5 * 0.9) and my.damage <= duke.damage * 1.13, x.name .. ': softer on Mythic')
            elseif x.tier == 'opener' then check(near(my.damage, x.damage * 1.4) and near(my.hp, x.hp * 1.5), x.name .. ': opener unchanged') end
            if x.tier ~= 'final' then check(near(h.damage, x.damage * 1.2) and near(h.hp, x.hp * 1.3), x.name .. ': Heroic unchanged') end
        end
    end
    -- every boss, on Mythic, alone and with six, to the end
    for _, x in ipairs(R.pool) do for _, n in ipairs({ 1, 6 }) do
        local q, m = lone(x.name, 3, n); local steps, both = 0, false
        while R.run and R.run.phase == 'fight' and steps < 500 do steps = steps + 1; if m:isAlive() then m:hurt(math.ceil(m:getMaxHP() * 0.01)) end; both = both or ((m.mods[xi.mod.UDMGPHYS] or 0) < 0 and (m.mods[xi.mod.UDMGMAGIC] or 0) < 0); tick() end
        check(R.run and R.run.phase == 'done' and not both, x.name .. ' on Mythic x' .. n); check(said(q, x.phase.say) and said(q, 'makes a last stand!') and (n == 1 or said(q, 'turns on ')), x.name .. ': all of it was seen'); tick(12); for _, s in ipairs(spawned) do assert(not s.up, 'left standing ' .. s.name) end
    end end
    -- the change at half health and the last stand don't wait behind other tricks, and a guard ends with the change
    do local q, m, fight, x = lone('Widowglass', 3); fight.plan = { { name = 'call', at = 60 }, { name = 'phase', at = 50 }, { name = 'shell', at = 45 }, { name = 'stand', at = 10 } }; fight.shell = { step = 'shut', till = T + 100 }; m.hp = math.floor(m.maxhp * 0.45); tick()
        check(said(q, x.phase.say) and not fight.shell and not fight.call and m.mods[xi.mod.UDMGPHYS] == 2500, 'the change comes first'); m.hp = math.floor(m.maxhp * 0.08); tick(); check(fight.stand, 'and so does the last stand') end
    -- the tank holds both of two, also the one it never hit
    reset(); p = squad(6); p.vars[V.H] = 1; cmd(p, 'mythic'); untilBoss(); f = R.run.fight; b = mobs[f.twin.id]; local tank, mate = R.tankOf(p.party), p.party[4]; b.setCE = function(self, t, v) if self.knows and self.knows[t.id] then M.setCE(self, t, v) end end; tank.engaged = true; mobs[f.id]:hurt(1); b:updateEnmity(mate); b:setCE(mate, 900); tick(2); check(b:getCE(tank) > 900, 'the tank holds the second one too: ' .. b:getCE(tank))
    -- the next boss is told before the blessing
    reset(); p = squad(6); cmd(p, 'start'); untilBoss():hurt(1e6); tick(); check(said(p, 'Coming up: ' .. R.run.bosses[2].intro), 'told what comes'); for _, x in ipairs(R.pool) do for _, h in pairs(R.helps) do for _, name in ipairs(h) do local ok; for _, bl in ipairs(R.blessings) do ok = ok or bl.name == name end; check(ok, 'a real blessing: ' .. name) end end; check(#R.goodAgainst(x, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }) > 0, x.name .. ': something helps') end
end
for _, l in ipairs(logged) do check(not l:find('[boss_rush]', 1, true) or l:find('upgraded') or l:find('bought') or l:find('fight: ') or l:find('rivals: '), 'log: ' .. l) end
print = realprint; print(string.format('%d passed, %d failed', passed, failed)); os.exit(failed == 0 and 0 or 1)
