-----------------------------------
-- Boss Rush: squads (part of Boss Rush for XI: Forever Offline; works only beside boss_rush.lua)
--
--   !bossrush squad    pick a squad for Boss Rush, then confirm
--
-- What it does to your squad, after you say yes: gives your first five mates the jobs of the squad you picked, raises those
-- jobs to YOUR level where they are lower (and their support jobs to half of it), picks Boss Rush gambits for them, and
-- turns squad auto-equip on. It writes their old jobs in the chat first. A gambit set you chose by hand is kept.
--
-- The gambits (rule sets) live in this file only. They are added to the server's list in memory: your own file of rule sets
-- (squad_rulesets_data.lua) is never written. Without this file the mates simply go back to the server's own gambits.
-----------------------------------
require('modules/module_utils')
-----------------------------------
local m = Module:new('boss_rush_squads')

xi = xi or {}
xi.bossRush = xi.bossRush or {}
local R = xi.bossRush
local RULES = 'modules/custom/lua/squad_rulesets'
local NAMES = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH' }
local J = {}
for id, name in ipairs(NAMES) do
    J[name] = id
end

R.lineups =
{
    { key = 'tank', name = 'I tank', tip = 'You hold the boss, as a Paladin: that is the job the healers look after as the tank. Nobody takes over when you fall.',
        jobs = { { J.WHM, J.BLM }, { J.RDM, J.WHM }, { J.BRD, J.WHM }, { J.SAM, J.DRK }, { J.DRK, J.SAM } } },
    { key = 'safe', name = 'A mate tanks, safe', tip = 'For any job. A Paladin tanks, two mates heal.',
        jobs = { { J.PLD, J.WAR }, { J.WHM, J.BLM }, { J.RDM, J.WHM }, { J.BRD, J.WHM }, { J.DRK, J.SAM } } },
    { key = 'fast', name = 'A mate tanks, fast', tip = 'For any job. More damage, one healer.',
        jobs = { { J.PLD, J.WAR }, { J.WHM, J.BLM }, { J.BRD, J.WHM }, { J.SAM, J.WAR }, { J.DRK, J.SAM } } },
}

-- A boss wears COMMITMENT while it winds up (stun it) and DEDICATION while it prays or cures (stun or silence it): signs
-- that do nothing on a monster, for rules like these. Use them in your own sets too.
R.squadSets =
{
    {
        num = 9603, id = 'bossrush.whm', name = 'WHM - Boss Rush', job = 'WHM', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'SELF', cond = { 'PARTY_COUNT', { cmp = 'AT_LEAST', count = 2, hp_below = 40 } }, action = { 'ja', 'BENEDICTION' } },
            { id = 'r2', on = true, target = 'TANK', cond = { 'HPP_LT', 60 }, action = { 'family', 'CURE' } },
            { id = 'r3', on = true, target = 'PARTY', cond = { 'HPP_LT', 40 }, action = { 'family', 'CURE' } },
            { id = 'r4', on = true, target = 'TARGET', cond = { 'STATUS', 'DEDICATION' }, cond2 = { 'NOT_IMMUNE_TO', { immunity = 'SILENCE' } }, action = { 'spell', 'SILENCE' }, wake = true },
            { id = 'r5', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'DEDICATION' } }, action = { 'spell', 'SILENCE' }, wake = true },
            { id = 'r6', on = true, target = 'PARTY', cond = { 'HPP_LT', 70 }, cond2 = { 'PARTY_COUNT', { cmp = 'AT_LEAST', count = 3, hp_below = 70 } }, action = { 'family', 'CURAGA' } },
            { id = 'r7', on = true, target = 'TANK', cond = { 'HPP_LT', 90 }, action = { 'curefit' } },
            { id = 'r8', on = true, target = 'TANK', cond = { 'HPP_LT', 80 }, action = { 'family', 'CURE' } },
            { id = 'r9', on = true, target = 'PARTY', cond = { 'ALWAYS' }, action = { 'cleanse', 253 } },
            { id = 'r10', on = true, target = 'PARTY', cond = { 'HPP_LT', 70 }, action = { 'curefit' } },
            { id = 'r11', on = true, target = 'PARTY', cond = { 'HPP_LT', 60 }, action = { 'family', 'CURE' } },
            { id = 'r12', on = true, target = 'TANK', cond = { 'NOT_STATUS', 'REGEN' }, action = { 'family', 'REGEN' } },
            { id = 'r13', on = true, target = 'MELEE', include = { 'TANK' }, cond = { 'NOT_STATUS', 'HASTE' }, action = { 'family', 'HASTE' } },
            { id = 'r14', on = true, target = 'PARTY', cond = { 'NOT_STATUS', 'PROTECT' }, action = { 'family', 'PROTECTRA' } },
            { id = 'r15', on = true, target = 'PARTY', cond = { 'NOT_STATUS', 'SHELL' }, action = { 'family', 'SHELLRA' } },
            { id = 'r16', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'RERAISE' }, cond2 = { 'OUT_OF_COMBAT' }, action = { 'family', 'RERAISE' } },
            { id = 'r17', on = true, target = 'PARTY_FALLEN', cond = { 'OUT_OF_COMBAT' }, action = { 'family', 'RAISE' } },
        },
    },
    {
        num = 9605, id = 'bossrush.rdm', name = 'RDM - Boss Rush', job = 'RDM', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'TANK', cond = { 'HPP_LT', 55 }, action = { 'family', 'CURE' } },
            { id = 'r2', on = true, target = 'PARTY', cond = { 'HPP_LT', 45 }, action = { 'curefit' } },
            { id = 'r3', on = true, target = 'TARGET', conds = { { 'STATUS', 'DEDICATION' }, { 'NOT_IMMUNE_TO', { immunity = 'SILENCE' } } }, action = { 'spell', 'SILENCE' }, wake = true },
            { id = 'r4', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'DEDICATION' } }, action = { 'spell', 'SILENCE' }, wake = true },
            { id = 'r5', on = true, target = 'TANK', cond = { 'HPP_LT', 75 }, action = { 'curefit' } },
            { id = 'r6', on = true, target = 'SELF', conds = { { 'MPP_LT', 25 }, { 'HPP_GTE', 50 } }, action = { 'ja', 'CONVERT' } },
            { id = 'r7', on = true, target = 'CASTER', include = { 'HEALER' }, cond = { 'NOT_STATUS', 'REFRESH' }, action = { 'spell', 'REFRESH' } },
            { id = 'r8', on = true, target = 'MELEE', include = { 'TANK' }, cond = { 'NOT_STATUS', 'HASTE' }, action = { 'family', 'HASTE' } },
            { id = 'r9', on = true, target = 'TANK', cond = { 'NOT_STATUS', 'PHALANX' }, action = { 'family', 'PHALANX' } },
            { id = 'r10', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'PHALANX' }, action = { 'family', 'PHALANX' } },
            { id = 'r11', on = true, target = 'TARGET', cond = { 'DISPELLABLE' }, action = { 'spell', 'DISPEL' } },
            { id = 'r12', on = true, target = 'TARGET', cond = { 'NOT_STATUS', 'DIA' }, action = { 'family', 'DIA' }, retry = 30 },
            { id = 'r13', on = true, target = 'PARTY', cond = { 'NOT_STATUS', 'PROTECT' }, action = { 'family', 'PROTECT' } },
            { id = 'r14', on = true, target = 'PARTY', cond = { 'NOT_STATUS', 'SHELL' }, action = { 'family', 'SHELL' } },
        },
    },
    {
        num = 9607, id = 'bossrush.pld', name = 'PLD - Boss Rush', job = 'PLD', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'SELF', conds = { { 'HPP_LT', 30 }, { 'HAS_TOP_ENMITY' } }, action = { 'ja', 'INVINCIBLE' } },
            { id = 'r2', on = true, target = 'TARGET', cond = { 'STATUS', 'COMMITMENT' }, action = { 'ja', 'SHIELD_BASH' }, wake = true },
            { id = 'r3', on = true, target = 'TARGET', cond = { 'STATUS', 'DEDICATION' }, action = { 'ja', 'SHIELD_BASH' }, wake = true },
            { id = 'r4', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'ja', 'SHIELD_BASH' }, wake = true },
            { id = 'r5', on = true, target = 'TARGET', cond = { 'NOT_HAS_TOP_ENMITY' }, action = { 'ja', 'PROVOKE' } },
            { id = 'r6', on = true, target = 'ENEMY_ADD', cond = { 'ALWAYS' }, action = { 'ja', 'PROVOKE' } },
            { id = 'r7', on = true, target = 'TARGET', cond = { 'NOT_STATUS', 'FLASH' }, action = { 'spell', 'FLASH' } },
            { id = 'r8', on = true, target = 'SELF', cond = { 'HPP_LT', 50 }, cond2 = { 'NOT_STATUS', 'SENTINEL' }, action = { 'ja', 'SENTINEL' } },
            { id = 'r9', on = true, target = 'SELF', cond = { 'HPP_LT', 60 }, cond2 = { 'NOT_STATUS', 'RAMPART' }, action = { 'ja', 'RAMPART' } },
            { id = 'r10', on = true, target = 'SELF', cond = { 'HPP_LT', 60 }, cond2 = { 'NOT_STATUS', 'DEFENDER' }, action = { 'ja', 'DEFENDER' } },
            { id = 'r11', on = true, target = 'SELF', cond = { 'ENEMY_ECOSYSTEM', { ecosystem = 'UNDEAD' } }, cond2 = { 'NOT_STATUS', 'HOLY_CIRCLE' }, action = { 'ja', 'HOLY_CIRCLE' } },
            { id = 'r12', on = true, target = 'PARTY', cond = { 'HPP_LT', 45 }, action = { 'curefit' } },
            { id = 'r13', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'COPY_IMAGE' }, action = { 'family', 'UTSUSEMI' } },
            { id = 'r14', on = true, target = 'SELF', conds = { { 'TP_GTE', 1000 }, { 'SC_AVAILABLE', of = 'ENEMY' } }, action = { 'ws', 'BEST' } },
            { id = 'r15', on = true, target = 'SELF', cond = { 'TP_GTE', 1000 }, action = { 'ws', 'BEST' } },
        },
    },
    {
        num = 9608, id = 'bossrush.drk', name = 'DRK - Boss Rush', job = 'DRK', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'TARGET', cond = { 'STATUS', 'COMMITMENT' }, action = { 'ja', 'WEAPON_BASH' }, wake = true },
            { id = 'r2', on = true, target = 'TARGET', cond = { 'STATUS', 'DEDICATION' }, action = { 'ja', 'WEAPON_BASH' }, wake = true },
            { id = 'r3', on = true, target = 'TARGET', cond = { 'STATUS', 'COMMITMENT' }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r4', on = true, target = 'TARGET', cond = { 'STATUS', 'DEDICATION' }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r5', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r6', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'ja', 'WEAPON_BASH' }, wake = true },
            { id = 'r7', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'DEDICATION' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r8', on = true, target = 'SELF', conds = { { 'HPP_LT', 60, of = 'ENEMY' }, { 'HPP_GTE', 50 } }, action = { 'ja', 'BLOOD_WEAPON' } },
            { id = 'r9', on = true, target = 'SELF', conds = { { 'TP_GTE', 1000 }, { 'SC_AVAILABLE', of = 'ENEMY' } }, action = { 'ws', 'BEST' } },
            { id = 'r10', on = true, target = 'SELF', cond = { 'TP_GTE', 1000 }, action = { 'ws', 'BEST' } },
            { id = 'r11', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'LAST_RESORT' }, action = { 'ja', 'LAST_RESORT' } },
            { id = 'r12', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'HASSO' }, action = { 'ja', 'HASSO' } },
        },
    },
    {
        num = 9610, id = 'bossrush.brd', name = 'BRD - Boss Rush', job = 'BRD', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'PARTY', cond = { 'HPP_LT', 35 }, action = { 'curefit' } },
            { id = 'r2', on = true, target = 'TANK', cond = { 'NOT_STATUS', 'MINNE' }, action = { 'family', 'KNIGHTS_MINNE' } },
            { id = 'r3', on = true, target = 'TARGET', conds = { { 'NOT_STATUS', 'ELEGY' }, { 'NOT_IMMUNE_TO', { immunity = 'ELEGY' }, of = 'ENEMY' } }, action = { 'family', 'ELEGY' }, retry = 30 },
            { id = 'r4', on = true, target = 'MELEE', include = { 'TANK' }, cond = { 'NOT_STATUS', 'MARCH' }, action = { 'family', 'MARCH' } },
            { id = 'r5', on = true, target = 'CASTER', include = { 'HEALER' }, exclude = { 'MELEE' }, cond = { 'NOT_STATUS', 'BALLAD' }, action = { 'family', 'MAGES_BALLAD' } },
            { id = 'r6', on = true, target = 'MELEE', exclude = { 'TANK' }, cond = { 'NOT_STATUS', 'MINUET' }, action = { 'family', 'VALOR_MINUET' } },
        },
    },
    {
        num = 9612, id = 'bossrush.sam', name = 'SAM - Boss Rush', job = 'SAM', readonly = true, format = 'xifo-ruleset', version = 1,
        rules =
        {
            { id = 'r1', on = true, target = 'TARGET', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'ja', 'WEAPON_BASH' }, wake = true },
            { id = 'r2', on = true, target = 'TARGET', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r3', on = true, target = 'TARGET', conds = { { 'STATUS', 'DEDICATION' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r4', on = true, target = 'TARGET', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'ja', 'BLADE_BASH' }, wake = true },
            { id = 'r5', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'COMMITMENT' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r6', on = true, target = 'ENEMY_ADD', conds = { { 'STATUS', 'DEDICATION' } }, action = { 'spell', 'STUN' }, wake = true },
            { id = 'r7', on = true, target = 'SELF', conds = { { 'HPP_LT', 50, of = 'ENEMY' }, { 'TP_LT', 1000 } }, action = { 'ja', 'MEIKYO_SHISUI' } },
            { id = 'r8', on = true, target = 'SELF', cond = { 'HAS_TOP_ENMITY' }, action = { 'ja', 'THIRD_EYE' } },
            { id = 'r9', on = true, target = 'SELF', conds = { { 'TP_GTE', 1000 }, { 'SC_AVAILABLE', of = 'ENEMY' } }, action = { 'ws', 'BEST' } },
            { id = 'r10', on = true, target = 'SELF', conds = { { 'TP_GTE', 1000 }, { 'NOT_SC_AVAILABLE', of = 'ENEMY' }, { 'SC_PARTNER_READY' } }, action = { 'ws', 'BEST' } },
            { id = 'r11', on = true, target = 'SELF', cond = { 'TP_GTE', 1000 }, action = { 'ws', 'BEST' } },
            { id = 'r12', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'HASSO' }, action = { 'ja', 'HASSO' } },
            { id = 'r13', on = true, target = 'SELF', cond = { 'TP_LT', 1000 }, action = { 'ja', 'MEDITATE' } },
            { id = 'r14', on = true, target = 'SELF', conds = { { 'NOT_STATUS', 'LAST_RESORT' }, { 'NOT_HAS_TOP_ENMITY' } }, action = { 'ja', 'LAST_RESORT' } },
            { id = 'r15', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'WARCRY' }, action = { 'ja', 'WARCRY' } },
            { id = 'r16', on = true, target = 'SELF', cond = { 'NOT_STATUS', 'BERSERK' }, action = { 'ja', 'BERSERK' } },
        },
    },
}

local function tell(player, text, ...)
    player:printToPlayer('[Boss Rush] ' .. string.format(text, ...), xi.msg.channel.SYSTEM_3)
end

local function later(player, fn)
    player:timer(50, fn)
end

-- Adds the sets above to what the server reads from its file. Again after the server loaded its own code anew.
R.addSquadSets = function()
    local ok, rules = pcall(require, RULES)
    if not ok or type(rules) ~= 'table' or type(rules.loadFresh) ~= 'function' then
        return nil
    end

    if not rules.withBossRush then
        local fromFile = rules.loadFresh
        rules.loadFresh = function(...)
            local store = fromFile(...)
            for _, set in ipairs(R.squadSets) do
                if not store.byNum[set.num] and not store.byId[set.id] and #rules.setProblems(set) == 0 then
                    store.byNum[set.num], store.byId[set.id] = set, set
                    store.list[#store.list + 1] = set
                end
            end

            return store
        end
        rules.withBossRush = true
        rules.loaded = nil -- (what it kept from before)
    end

    return rules
end

local function jobLevel(mate, job)
    local info = mate.jobs and mate.jobs[job]
    return info and tonumber(info.level) or 1
end

local function raiseJob(mate, job, level)
    if jobLevel(mate, job) < level then
        SetSquadJob(mate.id, job, level, 0)
        mate.jobs = mate.jobs or {}
        mate.jobs[job] = { level = level, exp = 0 }
    end
end

-- Each job goes to a mate that already plays it; the others to the mates left, in slot order.
R.planSquad = function(squad, jobs)
    local mates, plan, used = {}, {}, {}
    for _, mate in ipairs(squad) do
        mates[#mates + 1] = mate
    end

    table.sort(mates, function(a, b)
        return a.slot < b.slot
    end)

    while #mates > #jobs do
        table.remove(mates)
    end

    for i, pair in ipairs(jobs) do
        for _, mate in ipairs(mates) do
            if not plan[i] and not used[mate.id] and mate.mjob == pair[1] then
                plan[i], used[mate.id] = mate, true
            end
        end
    end

    for i in ipairs(jobs) do
        for _, mate in ipairs(mates) do
            if not plan[i] and not used[mate.id] then
                plan[i], used[mate.id] = mate, true
            end
        end
    end

    return plan
end

-- Why this player's squad can't be changed now, or nil.
local function whyNot(player)
    if type(GetSquad) ~= 'function' or type(SetSquadJob) ~= 'function' or type(SaveSquadMate) ~= 'function' then
        return 'This server has no squad mates.'
    elseif player:getCharVar('[HC]Mode') ~= 0 or player:getCharVar('[HC]Looks') ~= 0 then
        return 'Not for a hardcore or randomized character: your squad stays as it is.'
    elseif player:getMainLvl() < R.settings.minLevel then
        return string.format('You need level %d, as for a run.', R.settings.minLevel)
    elseif player:isEngaged() then
        return 'Finish your fight first.'
    elseif R.run and R.run.humans and R.run.humans[player:getID()] then
        return 'Not during a run.'
    elseif #(GetSquad(player:getID()) or {}) == 0 then
        return 'You have no squad mates yet.'
    end
end

R.setSquad = function(player, lineup)
    local no = whyNot(player)
    if no then
        tell(player, no)
        return
    end

    local rules = R.addSquadSets()
    local store = rules and rules.load() or nil
    local okJ, Jobs = pcall(require, 'modules/custom/lua/squad_jobs')
    local level, before, after, kept = player:getMainLvl(), {}, {}, {}
    local plan = R.planSquad(GetSquad(player:getID()), lineup.jobs)
    local function jobs(mate)
        return string.format('%s %s/%s', mate.name, NAMES[mate.mjob] or '-', NAMES[mate.sjob] or '-')
    end

    for i, pair in ipairs(lineup.jobs) do
        local mate, main, sub = plan[i], pair[1], pair[2]
        if mate then
            before[#before + 1] = jobs(mate)
            if mate.mjob ~= main and okJ and type(Jobs) == 'table' then
                pcall(Jobs.swapJobSettings, player, mate.id, mate.mjob, main)
                if Jobs.roleVar then
                    player:setCharVar(Jobs.roleVar(mate.id), 0) -- (party role: by job)
                end
            end

            mate.mjob, mate.sjob = main, sub
            raiseJob(mate, main, level)
            raiseJob(mate, sub, math.max(1, math.floor(level / 2)))
            SaveSquadMate(player:getID(), mate.slot, mate)
            after[#after + 1] = jobs(mate)

            local set = store and store.byNum[9600 + main]
            if set and string.sub(set.id, 1, 9) == 'bossrush.' then
                if rules.selectedNum(player, mate.id, main) == 0 then
                    rules.select(player, mate.id, main, set)
                elseif rules.selectedNum(player, mate.id, main) ~= set.num then
                    kept[#kept + 1] = mate.name
                end
            end
        end
    end

    player:setCharVar('SQUAD_AUTOEQUIP', 1)
    if type(squadAutoEquip) == 'function' then
        for _, mate in ipairs(GetSquad(player:getID()) or {}) do
            pcall(squadAutoEquip, player, mate)
        end
    end

    tell(player, 'Before: %s.', table.concat(before, ', '))
    tell(player, 'Now: %s.', table.concat(after, ', '))
    if #after < #lineup.jobs then
        tell(player, 'You have fewer than five mates, so the rest of the squad is missing.')
    end

    if #kept > 0 then
        tell(player, '%s: your own gambit set was kept, so Boss Rush\'s stuns and cures are not in it. Choose "... - Boss Rush" for them if you want those.', table.concat(kept, ', '))
    end

    tell(player, 'To see it: !squad dismiss, then !squad call.')
    print(string.format('[boss_rush] squad "%s" for %s', lineup.name, player:getName()))
end

R.squadMenu = function(player)
    local no = whyNot(player)
    if no then
        tell(player, no)
        return
    end

    local options = {}
    for _, lineup in ipairs(R.lineups) do
        options[#options + 1] = { lineup.name, function(p)
            later(p, function(q)
                local wanted = {}
                for _, pair in ipairs(lineup.jobs) do
                    wanted[#wanted + 1] = NAMES[pair[1]] .. '/' .. NAMES[pair[2]]
                end

                tell(q, '%s: %s. %s', lineup.name, table.concat(wanted, ', '), lineup.tip)
                tell(q, 'This changes your first five mates\' jobs, raises those jobs to your level (%d) for good, and turns auto-equip on.', q:getMainLvl())
                q:customMenu({ title = 'Change your squad?', options =
                {
                    { 'Yes, change it', function(o) later(o, function(r) R.setSquad(r, lineup) end) end },
                    { 'No', function(o) tell(o, 'Nothing changed.') end },
                } })
            end)
        end }
    end

    options[#options + 1] = { 'Not now', function() end }
    player:customMenu({ title = 'A squad for Boss Rush', options = options })
end

m:addOverride('xi.server.onServerStart', function()
    super()
    pcall(R.addSquadSets)
end)

m:addOverride('xi.server.onTimeServerTick', function(...)
    local result = super(...)
    pcall(R.addSquadSets)
    return result
end)

return m
