-----------------------------------
-- Boss Rush for XI: Forever Offline (version 0.16.1, public test)
-- Idea by Redhairss.
--
-- Five named bosses back to back on Abdhaljs Isle-Purgonorgo: two openers and two champions drawn at random from a pool
-- of twelve (sometimes a rival squad takes a champion's place), then Duke Malvorath. Each kill pays Relic Marks, a number kept on your
-- character (no item and no client file). Marks pay for the whole relic upgrade (materials, coins and waiting time) and for relic armor.
--
-- INSTALL: see README.md. As a mod: modules/boss_rush/lua/ (the launcher does it). By hand: put this file and
--          boss_rush_squads.lua in modules/custom/late/, then STOP and PLAY.
-- REMOVE:  take the files away. Marks stay on the character (char var [BossRush]Marks) and do nothing.
--
--   !bossrush          the menu (also: talk to the Rush Marshal in Ru'Lude Gardens)
--   !bossrush start    begin a run, from any city
--   !bossrush heroic   tougher bosses that change at half health, double marks (also: !bossrush hard)
--   !bossrush mythic   tougher again, the two openers at once, 35 marks
--   !bossrush practice fight one boss of your choice, for no marks
--   !bossrush settings change the grind and the boss strength in the game (the owner of the world only)
--   !bossrush squad    change your squad mates' jobs and gambits for Boss Rush (boss_rush_squads.lua; it asks first)
--   !bossrush marks    how many marks you have
--   !bossrush shop     upgrade a relic (it must be in your inventory and not equipped)
--   !bossrush armor    relic armor for the job you are on
--   !bossrush leave    leave the arena
--   !bossrush report   your last run in a few lines, to send to somebody (jobs only, no names)
--   !bossrush look     the bosses with a new form stand beside you for half a minute (the owner only)
-----------------------------------
require('modules/module_utils')
-----------------------------------
local m = Module:new('boss_rush')

xi = xi or {}
xi.bossRush = xi.bossRush or {}
local R = xi.bossRush
R.VERSION = '0.18.3'

-----------------------------------
-- SETTINGS: everything you may want to change
-- The grind and the boss strength can also be changed in the game with !bossrush settings. What you pick there is kept
-- by the server and goes before the lines here, until you pick "As in the file".
-----------------------------------
R.settings =
{
    -- How long a relic takes: 'casual' (about 20 full clears), 'normal' (about 35) or 'hardcore' (about 60).
    grind      = 'normal',

    minLevel   = 70,   -- lowest level that may start a run
    health     = 0.5,  -- boss HP, times the numbers in the pool: lower = shorter fights
    damage     = 1.2,  -- boss damage, the same way: higher = harder hits
    attack     = 1.0,  -- how well their hits go through armor (R.might below)

    strength   = 'standard', -- one of R.strengths below, on top of health and damage

    -- Heroic (called Hard before 0.18.0, so its settings still are), on top of all that
    hardHealth = 1.3,
    hardDamage = 1.2,
    hardLevels = 2,
    hardMarks  = 2,    -- marks times this
    -- Mythic, the same way
    mythicHealth = 1.5,
    mythicDamage = 1.4,
    mythicLevels = 3,
    mythicMarks  = 3.5,
    allTiers     = false, -- true: Heroic and Mythic are open from the start

    -- Every lost run makes the next one this much easier, up to easeMax times. A full clear sets it back.
    easeStep   = 0.06,
    easeMax    = 5,

    restSeconds   = 25,   -- between two bosses
    arriveSeconds = 60,   -- how long the first boss waits for your squad
    linkshellAlerts = true, -- the urgent lines once more in the linkshell's color, for who only watches that chat (only the players in the run see them)
    screenBars    = false, -- named bars beside the timer in the game's own display. The game was seen to show the timer only.
    runMinutes    = 90,   -- a run is closed after this long

    payTimes   = 1,    -- all marks times this: 2 = double. For who wants to gear many jobs.
    firstJob   = 0,    -- marks for your first full clear on each job, on top (60 = a set of relic armor at the casual prices)
    marksCap   = 5000,
}

-- Your own numbers, in a file that updates leave alone (the launcher's install has it: boss_rush_settings.lua).
do
    local ok, own = pcall(require, 'modules/boss_rush/lua/boss_rush_settings')
    for key, value in pairs(ok and type(own) == 'table' and own or {}) do
        if type(value) == type(R.settings[key]) then
            R.settings[key] = value
        else
            print('[boss_rush] boss_rush_settings.lua: ' .. tostring(key) .. ' is not a setting, or not the right kind of value')
        end
    end
end

-- What makes a boss dangerous, by tier, for a squad at level 75 (less below that). attack is measured against your
-- defense: the big monsters of the game have 440 to 560. double, triple: chance in 100 to hit twice or three times.
-- Those kill in one blow anybody who is not a tank, so they are rare; haste (percent less time between hits) does the
-- work instead. weapon: damage added to every plain hit (Fafnir has 50, Tiamat 150), left out of special moves, which hit
-- the whole squad and are strong enough. regain: TP every 3 seconds, so special moves keep coming.
R.might =
{
    opener   = { attack = 460, accuracy = 380, double = 10, triple = 0, haste = 20, weapon = 70,  regain = 30 },
    champion = { attack = 500, accuracy = 395, double = 10, triple = 0, haste = 25, weapon = 95,  regain = 40 },
    final    = { attack = 510, accuracy = 400, double = 10, triple = 0, haste = 20, weapon = 95,  regain = 40 },
    rival    = { attack = 500, accuracy = 395, double = 5,  triple = 0, haste = 20, weapon = 95,  regain = 20 }, -- (a rival squad's fighters)
    caster   = { attack = 400, accuracy = 380, double = 0,  triple = 0, haste = 0,  weapon = 60,  regain = 0, magic = 230 }, -- (and its mages)
    helper   = { attack = 320, accuracy = 340, double = 0,  triple = 0, haste = 0,  weapon = 0,   regain = 0 },
}

-- Bosses stay on your tank: whoever comes first in this list of jobs. The tank has to have done something to the boss, be
-- alive and be within reach; then it is kept this far ahead of everybody else in the boss's anger (1.2: a fifth). Somebody
-- who hits very hard can still pull a boss for a few seconds. grip = 0 leaves it all to the squad.
R.grip  = 1.2

-- Silence from a boss's moves (up to two minutes on some of them) is over after this many seconds.
R.silenceLast = 12
R.tanks = { xi.job.PLD, xi.job.RUN, xi.job.NIN, xi.job.WAR }

-- BLESSINGS: after every boss but the last, whoever started the run picks one of three for the whole squad, until the run
-- is over. mods: added to everybody. clean: nobody took a blessing the whole run, and it was a full clear: marks on top.
--   again: one more second chance for every player; opening: wind-ups and prayers break this much easier (0.8: at 8% not 10%)
--   short: at most 16 letters, for the menu (150 letters in all) and the display on the screen
R.blessingCount = 3
R.cleanMarks    = 2
R.blessings =
{
    { name = 'Stone Skin',   short = 'Damage taken -3%', text = 'everybody takes 3% less damage',          mods = { DMG = -300 } }, -- (hundredths of a percent)
    { name = 'Fury',         short = 'Attack/Magic +4%', text = 'Attack and Magic Attack +4%',             mods = { ATTP = 4, MATT = 4 } },
    { name = 'Tailwind',     short = 'Haste, Cast +3%',  text = 'Haste +3%, Fast Cast +3%',                mods = { HASTE_ABILITY = 300, FASTCAST = 3 } },
    { name = 'Vigor',        short = 'Max HP +5%',       text = 'Max HP +5%',                              mods = { HPP = 5 } },
    { name = 'Wellspring',   short = 'Regen, Refresh',   text = 'Regen +2, Refresh +1',                    mods = { REGEN = 2, REFRESH = 1 } },
    { name = 'True Aim',     short = 'Accuracy +8',      text = 'Accuracy, Ranged and Magic Accuracy +8',  mods = { ACC = 8, RACC = 8, MACC = 8 } },
    { name = 'Kind Hands',   short = 'Cures +7%',        text = 'cures heal everybody for 7% more',        mods = { CURE_POTENCY_RCVD = 7 } },
    { name = 'Battle Tempo', short = 'TP over time',     text = 'everybody gains TP over time',            mods = { REGAIN = 7 } },
    { name = 'Last Breath',  short = '1 extra revive',   text = 'one more second chance for every player', again = true },
    { name = 'Keen Eye',     short = 'Easier to break',  text = 'wind-ups and prayers are easier to break', opening = 0.8 },
}

-- GRADES, for a full clear: the time of the five fights together (rests don't count) and how often anybody fell.
-- par: seconds for each tier in a normal run at standard strength. The difficulty and a changed strength move it along.
R.par    = { opener = 90, champion = 125, final = 160 }
R.grades =
{
    { name = 'S', falls = 0,   time = 1.00, marks = 1 },
    { name = 'A', falls = 1,   time = 1.25, marks = 0 },
    { name = 'B', falls = 3,   time = 9999, marks = 0 },
    { name = 'C', falls = 9999, time = 9999, marks = 0 },
}

-- Boss strength: how much of the normal HP and damage they have.
R.strengths =
{
    relaxed  = 0.75,
    standard = 1.00,
    tough    = 1.20,
    brutal   = 1.40,
}

-- What each upgrade costs in marks: stage 1>2, 2>3, 3>4, 4>final. A full clear pays 10.
R.prices =
{
    casual   = { 10, 30,  60, 100 },
    normal   = { 20, 50, 110, 170 },
    hardcore = { 30, 80, 200, 300 },
}

-- What a piece of relic armor costs: head, body, hands, legs, feet, and the belt or cape that goes with them.
R.armorPrices =
{
    casual   = { 10, 15, 10, 10, 10,  5 }, -- a set: 60
    normal   = { 15, 25, 15, 15, 15, 10 }, -- a set: 95
    hardcore = { 25, 40, 25, 25, 25, 20 }, -- a set: 160
}

-- THE THREE DIFFICULTIES. Normal is the run as it always was. On Heroic and Mythic every boss also changes at half health (its
-- phase below), turns on one of your squad now and then (call) and makes a last stand. On Mythic it has two more tricks,
-- may use two at once, and the two openers come together.
R.modes = { 'Normal', 'Heroic', 'Mythic' }
--   call    at: HP percent on Heroic; more: on Mythic also here; last: seconds; soft: how hard it hits meanwhile (it is not the tank who
--           is hit); breakAt: how much of its health breaks it off, and so does a stun
--   stand   at: HP percent; every so many seconds it gets faster (haste, hundredths of a percent) and stronger, at most `times` times
--   pair    the two openers of a Mythic run: how much HP and damage each has; alone: the haste of the one who is left
R.call  = { at = 35, more = 62, last = 7, soft = 0.35, breakAt = 0.06, squad = 3 }
R.stand = { at = 10, every = 6, haste = 400, attack = 5, times = 5 }
R.pair  = { health = 0.65, damage = 0.6, alone = 1000, par = 150 }
-- On Mythic, times mythicHealth and mythicDamage: a champion fights alone but has more tricks than an opener. (Until 0.18.2 they
-- got the full increase and hit harder than the Duke.) The openers have R.pair, the Duke his own inMythic.
R.mythicFor = { champion = { health = 0.90, damage = 0.88 } }
R.extraTricks = { 'charge', 'flurry', 'prayer', 'ward', 'shell' } -- (Mythic: the first of these a boss does not know yet)

-- THE POOL. Every run draws from it: R.draw lists how many of each tier, in order. A boss of your last run is not drawn
-- again right away, except the final one. To add a boss, copy a line, give it a new name and pick its tier.
--   name    at most 15 letters (the game cuts longer ones)
--   hp      for a full party of six at level 75
--   look, flags, size, hitbox   the model, as in data/zones/*/mobs.yaml
--   tricks  what it does, from R.tricks; hard is the one more it gets on Heroic and Mythic
--   phase   Heroic and Mythic, at half health: say (the chat), title (at most 16 letters); haste, regain, attack: added; phys, magic: how
--           much more damage it takes from now on (hundredths of a percent); trick: starts right away; drop: a trick it gives up;
--           last and later: only for so many seconds, then this instead
--   skills  the list of moves it uses (data/mob_skill_lists.yaml)
--   moves   only these moves instead, where the list has some that end a fight on the spot (Doom, charm, 20 times damage)
R.draw = { 'opener', 'opener', 'champion', 'champion', 'final' }

R.pool =
{
    -- Openers
    {
        tier = 'opener', name = 'Zu\'Vho Ironback', marks = 1, levels = 1, hp = 16000, damage = 125,
        look = 782, flags = 157, size = 2, hitbox = 17, skills = 202, tricks = { 'shell' }, hard = 'rage',
        phase = { say = 'throws off his shell! He is faster now, but weapons hurt him more.', title = 'Shell is off!', haste = 1000, phys = 2000, drop = 'shell' },
        intro = 'Zu\'Vho Ironback pulls into his shell. Weapons do half damage: use magic, or wait for it to crack.',
    },
    {
        tier = 'opener', name = 'Warlord Gashbuk', marks = 1, levels = 2, hp = 17000, damage = 140,
        look = 1011, flags = 1181, size = 2, hitbox = 17, skills = 189, tricks = { 'rage' }, hard = 'charge',
        phase = { say = 'beats his war drum! His special moves come faster.', title = 'War drum!', regain = 50 },
        intro = 'Warlord Gashbuk goes berserk near death. Save your cures and big hits for the end.',
    },
    {
        tier = 'opener', name = 'Old Tidebreaker', marks = 1, levels = 1, hp = 16000, damage = 125,
        look = 357, flags = 157, size = 2, hitbox = 16, skills = 77, tricks = { 'ward' }, hard = 'shell',
        phase = { say = 'drinks up the foam and swells! He hits harder, but magic hurts him more.', title = 'Use magic now!', attack = 15, magic = 2500, drop = 'ward' },
        intro = 'Old Tidebreaker blows a ward of foam that halves magic. Weapons go straight through it.',
    },
    {
        tier = 'opener', name = 'Mourning Ossric', marks = 1, levels = 1, hp = 15000, damage = 125,
        look = 2389, flags = 157, size = 2, hitbox = 13, skills = 227, tricks = { 'rise' }, hard = 'flurry', new = true,
        moves = { xi.mobSkill.MEMENTO_MORI, xi.mobSkill.SILENCE_SEAL, xi.mobSkill.ENVOUTEMENT },
        helper = { name = 'Mourner', look = 564, flags = 131, size = 1, hitbox = 12, skills = 227 },
        phase = { say = 'mourns aloud, and the dead answer!', title = 'The dead rise!', trick = 'helpers' },
        intro = 'Mourning Ossric gets back up once when he is nearly beaten. Finish him fast to skip it.',
    },
    {
        tier = 'opener', name = 'Brokk Mudfist', marks = 1, levels = 2, hp = 17000, damage = 125,
        look = 1355, flags = 133, size = 2, hitbox = 13, skills = 59, tricks = { 'charge' }, hard = 'rage',
        phase = { say = 'loses his temper!', title = 'Temper!', haste = 500, trick = 'charge' },
        intro = 'Brokk Mudfist winds up for big moves. Stun him or hit him hard to knock the wind out of him.',
    },

    -- Champions
    {
        tier = 'champion', name = 'Kuu Zhaa Vesper', marks = 2, levels = 2, hp = 18000, damage = 130,
        look = 781, flags = 157, size = 2, hitbox = 17, skills = 360, tricks = { 'prayer' }, hard = 'ward',
        phase = { say = 'sings a battle hymn and strikes in time with it!', title = 'Battle hymn!', regain = 30, trick = 'flurry' },
        intro = 'Kuu Zhaa Vesper prays to heal. Silence, stun, or plain hard hitting breaks the prayer.',
    },
    {
        tier = 'champion', name = 'Blastix Bigfuse', marks = 2, levels = 3, hp = 20000, damage = 135,
        look = 718, flags = 133, size = 2, hitbox = 34, skills = 1172, tricks = { 'helpers' }, hard = 'charge',
        helper = { name = 'Fuse Runt', look = 718, flags = 133, size = 1, hitbox = 12, skills = 133 },
        phase = { say = 'lights every fuse at once! Special moves come much faster, but he forgets to guard himself.', title = 'Fuses are lit!', regain = 60, phys = 1000, magic = 1000 },
        intro = 'Blastix Bigfuse throws bombs and whistles for help. The helpers run off after a while.',
    },
    {
        tier = 'champion', name = 'Skarnwing', marks = 2, levels = 3, hp = 20000, damage = 130,
        look = 2391, flags = 157, size = 2, hitbox = 45, skills = 266, tricks = { 'flurry' }, hard = 'rage', new = true,
        moves = { xi.mobSkill.STORM_WING, xi.mobSkill.REAVING_WIND },
        phase = { say = 'takes to the air! Weapons hardly reach it for 20 seconds: use magic.', title = 'It is flying!', phys = -2500, magic = 2500, last = 20, later = { say = 'crashes down! Weapons hurt it more from now on.', title = 'It is down!', phys = 1500 } },
        intro = 'Skarnwing attacks in a flurry, then tires. Keep your tank healed until it slows down.',
    },
    {
        tier = 'champion', name = 'Widowglass', marks = 2, levels = 3, hp = 19000, damage = 130,
        look = 313, flags = 157, size = 2, hitbox = 16, skills = 236, tricks = { 'shell', 'helpers' }, hard = 'flurry', new = true,
        helper = { name = 'Glass Hatchling', look = 313, flags = 131, size = 1, hitbox = 13, skills = 236 },
        phase = { say = 'sheds her plates! She is much faster now, but weapons hurt her more.', title = 'Plates are off!', haste = 1200, phys = 2500, drop = 'shell' },
        intro = 'Widowglass hardens her plates and calls her young. The plates crack and the young run off.',
    },
    {
        tier = 'champion', name = 'Galecrown', marks = 2, levels = 3, hp = 20000, damage = 130,
        look = 336, flags = 157, size = 2, hitbox = 36, skills = 1004, tricks = { 'ward', 'flurry' }, hard = 'charge',
        phase = { say = 'calls a storm! Hold out for 20 seconds.', title = 'Storm: hold out!', haste = 2000, last = 20, later = { say = 'has no wind left! Everything hurts it more from now on.', title = 'No wind left!', haste = -2000, phys = 1500, magic = 1500 } },
        intro = 'Galecrown hides behind a wall of wind that halves magic, then strikes in a flurry.',
    },
    {
        tier = 'champion', name = 'Jorund Skybane', marks = 2, levels = 3, hp = 21000, damage = 130,
        look = 739, flags = 157, size = 2, hitbox = 45, skills = 127, tricks = { 'charge', 'rage' }, hard = 'shell', new = true,
        phase = { say = 'throws away caution! He hits harder, and everything hurts him more.', title = 'No more caution!', attack = 15, phys = 1500, magic = 1500 },
        intro = 'Jorund Skybane winds up for big moves and goes berserk near death. Stun is your friend.',
    },
    {
        tier = 'champion', name = 'Thunderhoof', marks = 2, levels = 4, hp = 22000, damage = 130,
        look = 2226, flags = 157, size = 2, hitbox = 29, skills = 51, tricks = { 'charge', 'flurry' }, hard = 'rage', new = true,
        moves = { xi.mobSkill.RAMPANT_STANCE, xi.mobSkill.WRATH_OF_ZEUS },
        phase = { say = 'runs with lightning! It is faster, but magic hurts it more.', title = 'Lightning!', haste = 1000, magic = 2500 },
        intro = 'Thunderhoof winds up for big moves, then attacks in a flurry.',
    },

    -- The last boss of every run
    {
        tier = 'final', name = 'Duke Malvorath', marks = 4, levels = 4, hp = 25000, damage = 130,
        look = 1846, flags = 159, size = 3, hitbox = 25, skills = 169, tricks = { 'shell', 'prayer', 'helpers', 'rage' }, hard = 'charge', new = true,
        inHard = { health = 1.2, damage = 1.1, helperHit = 0.35 }, inMythic = { health = 1.3, damage = 1.15, helperHit = 0.35 }, -- (2026-12-26: five tricks and two helpers on top of the usual 1.3 and 1.2 were too much)
        moves = { xi.mobSkill.BLOODRAKE, xi.mobSkill.WINGS_OF_GEHENNA, xi.mobSkill.NOSFERATUS_KISS, xi.mobSkill.HELIOVOID },
        helper = { name = 'Grave Thrall', look = 564, flags = 131, size = 1, hitbox = 12, skills = 227 },
        phase = { say = 'turns to mist! Weapons hardly touch him for 15 seconds: use magic.', title = 'Mist: use magic!', phys = -2500, last = 15, later = { say = 'takes his body back, and his moves come faster.', title = 'He is back!', phys = 1000, regain = 20 } },
        intro = 'Duke Malvorath, lord of the vampyrs, drinks your blood to heal and knows half the tricks on this island.',
    },
}

-- RIVAL SQUADS: now and then a squad of adventurers stands in for one of the two champions. All of them have to fall, in
-- any order. hp is all of them together (part: whose share is whose), damage as above (hit: each one's share of it).
--   job   PLD  while it stands near them, the others take less damage (guard)
--         WHM  casts cures on the weakest of them; stun it, silence it or bring it down. On Heroic and Mythic it raises one, once
--         BLM  casts at anybody, and every third time at everybody around its target
--         THF  slips past your tank for a few seconds and goes for somebody else; a stun ends it
-- The last one standing fights faster.
R.rivalChance = 0.25
R.rivals =
{
    {
        tier = 'champion', name = 'Raven Company', marks = 2, levels = 2, hp = 19000, damage = 130, par = 165, tricks = {},
        intro = 'Four adventurers. Their knight shields them, their healer cures them: who goes down first is up to you.',
        squad =
        {
            { name = 'Ser Halvard', job = 'PLD', race = 1, face = 10, part = 0.30, hit = 0.42, tier = 'rival' },
            { name = 'Mirelle',     job = 'WHM', race = 4, face = 6,  part = 0.22, hit = 0.17, tier = 'caster' },
            { name = 'Quillon',     job = 'BLM', race = 5, face = 11, part = 0.22, hit = 0.17, tier = 'caster' },
            { name = 'Sable',       job = 'THF', race = 7, face = 8,  part = 0.26, hit = 0.55, tier = 'rival' },
        },
    },
}

R.rivalRules =
{
    guard  = 0.25, near = 12,               -- the knight: how much less damage the others take, within how many yalms of it
    cure   = { every = 14, heal = 0.03 },   -- (on top of the Cure III itself) seconds between two casts; how much of all its HP the one cured gets back
    spell  = { every = 11 },
    dive   = { every = 26, last = 8 },
    first  = { cure = 6, spell = 4, dive = 10 }, -- seconds from your first hit to the first of each
    raise  = { after = 14, last = 8, hp = 40, breakAt = 0.10 }, -- (Hard) seconds after a fall; the wind-up; the HP it comes back with
    last   = 2500,                          -- the last one standing: 25% faster
    remind = 20,                            -- and named again every so many seconds, so nobody leaves one behind
    sleep  = 15,                            -- Sleep and Silence on them are over after this many seconds
}

-- At which HP percent each trick is used, and what it does. A boss with several tricks
-- uses each of them less often: that is the second list.
R.tricks =
{
    shell   = { at = { 75, 45 }, last = 15, crack = 12 },
    prayer  = { at = { 65, 30 }, last = 9, heal = 0.10, breakAt = 0.10 },
    helpers = { at = { 55 },     last = 45 },
    rage    = { at = { 25 } },
    ward    = { at = { 75, 40 }, last = 20 },
    flurry  = { at = { 70, 35 }, last = 12, tired = 12 },
    charge  = { at = { 75, 50, 25 }, last = 8, breakAt = 0.10 },
    rise    = { at = { 12 }, to = 27 },
}

R.mixedTricks =
{
    shell   = { at = { 80 } },
    prayer  = { at = { 60 } },
    helpers = { at = { 45 } },
    rage    = { at = { 20 } },
    ward    = { at = { 75 } },
    flurry  = { at = { 40 } },
    charge  = { at = { 65, 30 } },
    rise    = { at = { 12 } },
}

-- Boss HP and damage by how many of you are there (you + squad). Six is 1.0.
R.healthFor = { 0.20, 0.36, 0.52, 0.68, 0.84, 1.00 }
R.damageFor = { 0.45, 0.55, 0.66, 0.78, 0.90, 1.00 }

-- The open field in the middle of the island: flat and free for 30 yalms around the boss, by the server's own walking map.
-- (Until 0.6.0 this was the Wyverns' camp, x -492, z -519: a rock stands where the bosses came out.)
R.arena = { zone = xi.zone.ABDHALJS_ISLE_PURGONORGO, x = -375.0, y = -3.7, z = -454.5 }
R.exit  = { zone = xi.zone.RULUDE_GARDENS, x = 0, y = 3, z = -9, rot = 192 }

-----------------------------------
-- Relics: stage 1, 2, 3, 4 and the finished weapon
-----------------------------------
local I = xi.item
R.relics =
{
    { 'Spharai',      I.RELIC_KNUCKLES, I.MILITANT_KNUCKLES, I.DYNAMIS_KNUCKLES, I.CAESTUS,          I.SPHARAI_75 },
    { 'Mandau',       I.RELIC_DAGGER,   I.MALEFIC_DAGGER,    I.DYNAMIS_DAGGER,   I.BATARDEAU,        I.MANDAU_75 },
    { 'Excalibur',    I.RELIC_SWORD,    I.GLYPTIC_SWORD,     I.DYNAMIS_SWORD,    I.CALIBURN,         I.EXCALIBUR_75 },
    { 'Ragnarok',     I.RELIC_BLADE,    I.GILDED_BLADE,      I.DYNAMIS_BLADE,    I.VALHALLA,         I.RAGNAROK_75 },
    { 'Guttler',      I.RELIC_AXE,      I.LEONINE_AXE,       I.DYNAMIS_AXE,      I.OGRE_KILLER,      I.GUTTLER_75 },
    { 'Bravura',      I.RELIC_BHUJ,     I.AGONAL_BHUJ,       I.DYNAMIS_BHUJ,     I.ABADDON_KILLER,   I.BRAVURA_75 },
    { 'Gungnir',      I.RELIC_LANCE,    I.HOTSPUR_LANCE,     I.DYNAMIS_LANCE,    I.GAE_ASSAIL,       I.GUNGNIR_75 },
    { 'Apocalypse',   I.RELIC_SCYTHE,   I.MEMENTO_SCYTHE,    I.DYNAMIS_SCYTHE,   I.BEC_DE_FAUCON,    I.APOCALYPSE_75 },
    { 'Kikoku',       I.IHINTANTO,      I.MIMIZUKU,          I.ROGETSU,          I.YOSHIMITSU,       I.KIKOKU_75 },
    { 'Amanomurakumo', I.ITO,           I.HAYATEMARU,        I.OBOROMARU,        I.TOTSUKANOTSURUGI, I.AMANOMURAKUMO_75 },
    { 'Mjollnir',     I.RELIC_MAUL,     I.BATTERING_MAUL,    I.DYNAMIS_MAUL,     I.GULLINTANI,       I.MJOLLNIR_75 },
    { 'Claustrum',    I.RELIC_STAFF,    I.SAGES_STAFF,       I.DYNAMIS_STAFF,    I.THYRUS,           I.CLAUSTRUM_75 },
    { 'Annihilator',  I.RELIC_GUN,      I.MARKSMANS_GUN,     I.DYNAMIS_GUN,      I.FERDINAND,        I.ANNIHILATOR_75 },
    { 'Gjallarhorn',  I.RELIC_HORN,     I.PYRRHIC_HORN,      I.DYNAMIS_HORN,     I.MILLENNIUM_HORN,  I.GJALLARHORN_75 },
    { 'Yoichinoyumi', I.RELIC_BOW,      I.WOLVER_BOW,        I.DYNAMIS_BOW,      I.FUTATOKOROTO,     I.YOICHINOYUMI_75 },
    { 'Aegis',        I.RELIC_SHIELD,   I.BULWARK_SHIELD,    I.DYNAMIS_SHIELD,   I.ANCILE,           I.AEGIS_75 },
}

-----------------------------------
-- Relic armor: head, body, hands, legs, feet, belt or cape. The words are the item's name; keyOf finds the item by it.
-----------------------------------
local J = xi.job
R.armor =
{
    [J.WAR] = { 'Warrior\'s', 'Mask', 'Lorica', 'Mufflers', 'Cuisses', 'Calligae', 'Stone' },
    [J.MNK] = { 'Melee', 'Crown', 'Cyclas', 'Gloves', 'Hose', 'Gaiters', 'Cape' },
    [J.WHM] = { 'Cleric\'s', 'Cap', 'Bliaut', 'Mitts', 'Pantaloons', 'Duckbills', 'Belt' },
    [J.BLM] = { 'Sorcerer\'s', 'Petasos', 'Coat', 'Gloves', 'Tonban', 'Sabots', 'Belt' },
    [J.RDM] = { 'Duelist\'s', 'Chapeau', 'Tabard', 'Gloves', 'Tights', 'Boots', 'Belt' },
    [J.THF] = { 'Assassin\'s', 'Bonnet', 'Vest', 'Armlets', 'Culottes', 'Poulaines', 'Cape' },
    [J.PLD] = { 'Valor', 'Coronet', 'Surcoat', 'Gauntlets', 'Breeches', 'Leggings', 'Cape' },
    [J.DRK] = { 'Abyss', 'Burgeonet', 'Cuirass', 'Gauntlets', 'Flanchard', 'Sollerets', 'Cape' },
    [J.BST] = { 'Monster', 'Helm', 'Jackcoat', 'Gloves', 'Trousers', 'Gaiters', 'Belt' },
    [J.BRD] = { 'Bard\'s', 'Roundlet', 'Justaucorps', 'Cuffs', 'Cannions', 'Slippers', 'Cape' },
    [J.RNG] = { 'Scout\'s', 'Beret', 'Jerkin', 'Bracers', 'Braccae', 'Socks', 'Belt' },
    [J.SAM] = { 'Saotome', 'Kabuto', 'Domaru', 'Kote', 'Haidate', 'Sune-Ate', 'Koshi-Ate' },
    [J.NIN] = { 'Koga', 'Hatsuburi', 'Chainmail', 'Tekko', 'Hakama', 'Kyahan', 'Sarashi' },
    [J.DRG] = { 'Wyrm', 'Armet', 'Mail', 'Finger Gauntlets', 'Brais', 'Greaves', 'Belt' },
    [J.SMN] = { 'Summoner\'s', 'Horn', 'Doublet', 'Bracers', 'Spats', 'Pigaches', 'Cape' },
    [J.BLU] = { 'Mirage', 'Keffiyeh', 'Jubbah', 'Bazubands', 'Shalwar', 'Charuqs', 'Mantle' },
    [J.COR] = { 'Commodore', 'Tricorne', 'Frac', 'Gants', 'Trews', 'Bottes', 'Belt' },
    [J.PUP] = { 'Pantin', 'Taj', 'Tobe', 'Dastanas', 'Churidars', 'Babouches', 'Cape' },
    [J.DNC] = { 'Etoile', 'Tiara', 'Casaque', 'Bangles', 'Tights', 'Toe Shoes', 'Cape' },
    [J.SCH] = { 'Argute', 'Mortarboard', 'Gown', 'Bracers', 'Pants', 'Loafers', 'Belt' },
    -- (Forever v0.5.10) five pieces each, by number: they have no names in the server's item list
    [J.GEO] = { 'Lodestone', 'Galero', 'Tunic', 'Mitaines', 'Pants', 'Sandals', ids = { 24357, 24356, 24353, 24355, 24354 } },
    [J.RUN] = { 'Sigil', 'Bandeau', 'Coat', 'Mitons', 'Trousers', 'Bottes', ids = { 24369, 24372, 24368, 24371, 24370 } },
}

-- 'Warrior\'s Lorica' -> 'WARRIORS_LORICA', its name in scripts/enum/item.lua
local function keyOf(name)
    return (string.upper(name):gsub('\'', ''):gsub('[ %-]', '_'))
end

-----------------------------------
-- Small helpers
-----------------------------------
local VAR  = { MARKS = '[BossRush]Marks', EASE = '[BossRush]Ease', CLEARS = '[BossRush]Clears', BEST = '[BossRush]Best', BEST_HARD = '[BossRush]BestHard', BEST_MYTHIC = '[BossRush]BestMythic', JOBS = '[BossRush]Jobs' }
local BACK = { ZONE = '[BossRush]Zone', X = '[BossRush]X', Y = '[BossRush]Y', Z = '[BossRush]Z', ROT = '[BossRush]Rot' }

local function now()
    return GetSystemTime()
end

local function isBot(id)
    return type(BotIsBot) == 'function' and BotIsBot(id) == true
end

local function isHuman(entity)
    return entity:isPC() and not isBot(entity:getID())
end

-- What a reward is worth here (the shops' prices never go through this).
local function pay(marks)
    return math.floor(marks * math.max(0, R.settings.payTimes) + 0.5)
end

-- What a difficulty does with health, damage, levels and marks. 1 Normal, 2 Heroic, 3 Mythic.
local function modeOf(tier)
    local set = R.settings
    if tier == 3 then
        return { health = set.mythicHealth, damage = set.mythicDamage, levels = set.mythicLevels, marks = set.mythicMarks }
    elseif tier == 2 then
        return { health = set.hardHealth, damage = set.hardDamage, levels = set.hardLevels, marks = set.hardMarks }
    end

    return { health = 1, damage = 1, levels = 0, marks = 1 }
end

local function tierOf(theRun)
    return theRun.tier or (theRun.isHard and 2 or 1)
end

-- Heroic opens with a full clear, Mythic with one on Heroic (one on Hard, before 0.18.0, is the same)
R.isOpen = function(player, tier)
    return tier <= 1 or R.settings.allTiers == true or player:getCharVar(tier == 2 and VAR.CLEARS or VAR.BEST_HARD) > 0
end

local JOB_NAMES = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
-- the optional jobs: each pair is a switch in the launcher; off, or on an older server, they don't exist
local SWITCH = { [19] = 'ENABLE_SCH_DNC', [20] = 'ENABLE_SCH_DNC', [21] = 'ENABLE_GEO_RUN', [22] = 'ENABLE_GEO_RUN' }
local function jobOpen(job)
    local v = not SWITCH[job] or (xi.settings and xi.settings.main and xi.settings.main[SWITCH[job]])
    return v == true or (type(v) == 'number' and v ~= 0)
end

-- Has this job had its first full clear? VAR.JOBS: one bit a job.
R.jobDone = function(player, job)
    return bit.band(player:getCharVar(VAR.JOBS), bit.lshift(1, job)) ~= 0
end

local function say(player, text, ...)
    player:printToPlayer('[Boss Rush] ' .. string.format(text, ...), xi.msg.channel.SYSTEM_3)
end

local function show(player, menu)
    -- One menu closes before the next opens. fitMenu (Pankration) splits a menu that is too long for one packet.
    player:timer(100, function(p)
        local fit = xi.pankration and xi.pankration.fitMenu
        p:customMenu(fit and fit(p, menu) or menu)
    end)
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

-- Everyone in the player's party and alliance, squad mates included, each once.
local function companyOf(player)
    local seen, list = {}, {}
    for _, group in ipairs({ player:getPartyWithTrusts() or {}, player:getAlliance() or {}, { player } }) do
        for _, member in pairs(group) do
            local id = member:getID()
            if not seen[id] then
                seen[id] = true
                list[#list + 1] = member
            end
        end
    end

    return list
end

-----------------------------------
-- The two settings that can be changed in the game. The server keeps them as numbers: 0 is "as in the file".
-----------------------------------
R.options =
{
    grind    = { var = '[BossRush]Grind',    list = { 'casual', 'normal', 'hardcore' }, default = 'normal' },
    strength = { var = '[BossRush]Strength', list = { 'relaxed', 'standard', 'tough', 'brutal' }, default = 'standard' },
}

-- What counts now: picked in the game, else the file, else (a misspelled word) the default.
R.chosen = function(which)
    local option = R.options[which]
    local picked = option.list[GetServerVariable(option.var)]
    if picked then
        return picked
    end

    local word = string.lower(tostring(R.settings[which]))
    for _, name in ipairs(option.list) do
        if name == word then
            return name
        end
    end

    return option.default
end

-----------------------------------
-- The run. One at a time on a server.
-----------------------------------
local function run()
    return R.run
end

-- Characters of this run who are in the arena now.
local function present()
    local list, seen = {}, {}
    if not run() then
        return list
    end

    for id in pairs(run().humans) do
        local player = GetPlayerByID(id)
        if player and player:getZoneID() == R.arena.zone then
            for _, member in ipairs(companyOf(player)) do
                local memberId = member:getID()
                if
                    not seen[memberId] and
                    member:getZoneID() == R.arena.zone and
                    (run().humans[memberId] or not isHuman(member))
                then
                    seen[memberId] = true
                    list[#list + 1] = member
                end
            end
        end
    end

    return list
end

local function humansHere()
    local list = {}
    for id in pairs(run() and run().humans or {}) do
        local player = GetPlayerByID(id)
        if player and player:getZoneID() == R.arena.zone then
            list[#list + 1] = player
        end
    end

    return list
end

local function tellAll(text, ...)
    for _, player in ipairs(humansHere()) do
        say(player, text, ...)
    end
end

-- The same news, short, in the linkshell's color and without a speaker. It never reaches the linkshell itself.
local function linkshellAll(text, ...)
    if not R.settings.linkshellAlerts then
        return
    end

    for _, player in ipairs(humansHere()) do
        player:printToPlayer('[Boss Rush] ' .. string.format(text, ...), xi.msg.channel.NS_LINKSHELL)
    end
end

-- ON THE SCREEN: the game's own display of a timer and named bars, for those who keep their eyes off this chat. It needs no
-- add-on. bars: { title (at most 16 letters), value (0 to 100) }, at most six. (Mistglass reads the chat lines "Rest: ...",
-- "Boss N of M: ...", "Blessing: ...", "Only ... is left", "Not over yet: ..." and those of the tricks and makes banners of them: keep their words.)
local function display(seconds, bars)
    if not R.settings.screenBars then
        bars = nil
    end

    for _, player in ipairs(humansHere()) do
        pcall(player.objectiveUtility, player, { countdown = seconds, bars = bars }) -- (never worth stopping a fight for)
    end

    run().shown = true
end

local function hideDisplay()
    if not run().shown then
        return
    end

    run().shown, run().bars, run().timed = nil, nil, nil
    for id in pairs(run().humans) do
        local player = GetPlayerByID(id)
        if player then
            pcall(player.objectiveUtility, player) -- (with nothing: all of it goes; countdown(0) leaves a 000 standing)
        end
    end
end

-- Between two bosses: who is next, in how long, and the blessing just picked.
local function displayRest(blessing)
    local bars =
    {
        { title = string.format('Boss %d of %d', run().index, #run().bosses), value = math.floor(run().index * 100 / #run().bosses) },
        { title = run().bosses[run().index].name, value = 100 },
    }

    if blessing then
        bars[3] = { title = blessing.name, value = 100 }
        bars[4] = { title = blessing.short, value = 100 }
    end

    display(math.max(1, run().till - now()), bars)
end

-- In a fight: what to do right now with the seconds left for it, the special move that just began, and of a rival squad
-- everyone still up with their HP. Sent again only when something changed.
local function displayFight()
    local fight = run() and run().fight
    if not fight then
        return
    end

    local t, bars, key, seconds = now(), {}, '', nil
    if fight.alert and t < fight.alert.till then
        seconds = fight.alert.till - t
        bars[1] = { title = fight.alert.title, value = 100 }
        key = fight.alert.title .. fight.alert.till
    end

    if fight.move and t < fight.move.till then
        bars[#bars + 1] = { title = fight.move.title, value = 100 }
        key = key .. fight.move.title .. fight.move.till
    end

    for _, foe in ipairs(fight.awake and fight.foes or {}) do
        if not foe.dead and #bars < 6 then
            local percent = clamp(math.ceil(foe.percent or 100), 1, 100)
            bars[#bars + 1] = { title = foe.kind.name, value = percent }
            key = key .. foe.kind.name .. percent
        end
    end

    if not R.settings.screenBars and not seconds then
        bars = {} -- (nothing to count down)
    end

    if #bars == 0 then
        hideDisplay()
    elseif key ~= run().bars then
        if run().timed and not seconds then
            hideDisplay() -- (the old seconds would keep running)
        end

        run().bars, run().timed = key, seconds ~= nil
        display(seconds, bars)
    end
end

-- title: at most 16 letters, what to do or what is going on. The whole sentence is in the chat (tellAll).
local function alert(title, seconds, who)
    local fight = run() and run().fight
    if fight then
        if who then -- (urgent)
            linkshellAll('%s (%s)', title, who)
        end

        fight.alert = { title = title, till = now() + seconds }
        displayFight()
    end
end

-- The game's name of a move, from the server's own list of them: BLOODRAKE_1 is "Bloodrake".
local moveNames
local function moveName(id)
    if not moveNames then
        moveNames = {}
        for word, number in pairs(xi.mobSkill or {}) do
            if type(number) == 'number' then
                moveNames[number] = string.lower(word):gsub('_%d+$', ''):gsub('_', ' '):gsub('^%l', string.upper):gsub(' %l', string.upper)
            end
        end
    end

    return moveNames[id]
end

local function showMove(id)
    local fight, name = run() and run().fight, moveName(id)
    if fight and name then
        fight.move = { title = string.sub(name, 1, 16), till = now() + 4 }
        displayFight()
    end
end

local function clearBack(player)
    for _, name in pairs(BACK) do
        player:setCharVar(name, 0)
    end
end

local function keepBack(player)
    local pos = player:getPos()
    player:setCharVar(BACK.X, math.floor(pos.x * 100))
    player:setCharVar(BACK.Y, math.floor(pos.y * 100))
    player:setCharVar(BACK.Z, math.floor(pos.z * 100))
    player:setCharVar(BACK.ROT, pos.rot or 0)
    player:setCharVar(BACK.ZONE, player:getZoneID())
end

local function sendHome(player)
    if player:getZoneID() ~= R.arena.zone then
        return
    end

    local zone = player:getCharVar(BACK.ZONE)
    local x, y, z, rot = R.exit.x, R.exit.y, R.exit.z, R.exit.rot
    if zone == 0 then
        zone = R.exit.zone
    else
        x   = player:getCharVar(BACK.X) / 100
        y   = player:getCharVar(BACK.Y) / 100
        z   = player:getCharVar(BACK.Z) / 100
        rot = player:getCharVar(BACK.ROT)
    end

    clearBack(player)
    player:setPos(x, y, z, rot, zone)
end

local function removeMob(id)
    local mob = id and GetMobByID(id)
    if mob and mob:isSpawned() then
        DespawnMob(id)
    end
end

local function removeTwin(fight)
    if fight and fight.twin and not fight.twin.dead then
        removeMob(fight.twin.id)
    end
end

local function removeHelpers()
    local fight = run() and run().fight
    for _, id in ipairs(fight and fight.helpers or {}) do
        removeMob(id)
    end

    if fight then
        fight.helpers = {}
    end
end

-- Players who lay on the island when their run closed (or logged in there knocked out). They keep being offered a Raise,
-- and go home once they are up. Someone who took the home point is simply dropped from the list.
R.fallen = R.fallen or {}
R.bringHome = function()
    for id in pairs(R.fallen) do
        local player = GetPlayerByID(id)
        if not player or player:getZoneID() ~= R.arena.zone then
            R.fallen[id] = nil
        elseif player:isAlive() then
            R.fallen[id] = nil
            sendHome(player)
        elseif not player:hasRaiseTractorMenu() then
            player:sendRaise(3)
        end
    end
end

-- Nobody loses experience by falling in a run, squad mates included: "experience kept" goes up to 100 percent while they
-- are here, and what was added comes off again when the run is over.
local function keepExp()
    for _, member in ipairs(present()) do
        local missing = 100 - member:getMod(xi.mod.EXPERIENCE_RETAINED)
        if missing > 0 then
            member:addMod(xi.mod.EXPERIENCE_RETAINED, missing)
            run().kept[member:getID()] = missing
        end
    end
end

local function endKeepExp(player)
    for _, member in ipairs(companyOf(player)) do
        local added = run().kept[member:getID()]
        if added and member:getMod(xi.mod.EXPERIENCE_RETAINED) >= 100 then
            member:delMod(xi.mod.EXPERIENCE_RETAINED, added)
        end

        run().kept[member:getID()] = nil
    end
end

-----------------------------------
-- Blessings
-----------------------------------
-- What is on somebody is noted on them, so it goes on once and comes off once. A new body (after a zone line, or a squad
-- mate called again) starts without both.
local function bless(member)
    local changed = false
    for _, n in ipairs(run().blessed) do
        local key = 'BOSS_RUSH_BLESS_' .. n
        if R.blessings[n].mods and member:getLocalVar(key) == 0 then
            member:setLocalVar(key, 1)
            for mod, amount in pairs(R.blessings[n].mods) do
                member:addMod(xi.mod[mod], amount)
            end

            changed = true
        end
    end

    if changed then
        member:updateHealth()
    end
end

local function unbless(player)
    for _, member in ipairs(companyOf(player)) do
        local changed = false
        for n, blessing in ipairs(R.blessings) do
            local key = 'BOSS_RUSH_BLESS_' .. n
            if member:getLocalVar(key) ~= 0 then
                member:setLocalVar(key, 0)
                for mod, amount in pairs(blessing.mods) do
                    member:delMod(xi.mod[mod], amount)
                end

                changed = true
            end
        end

        if changed then
            member:updateHealth()
        end
    end
end

local function hasBlessing(what)
    for _, n in ipairs(run() and run().blessed or {}) do
        if R.blessings[n][what] then
            return R.blessings[n][what]
        end
    end
end

-- how much HP (a part of all of it) breaks a wind-up or a prayer now
R.breakAt = function(trick)
    return R.tricks[trick].breakAt * (hasBlessing('opening') or 1)
end

-- the one who picks: whoever started the run, else any player still here
local function leader()
    local here = humansHere()
    for _, player in ipairs(here) do
        if player:getID() == run().leader then
            return player
        end
    end

    return here[1]
end

R.takeBlessing = function(player, round, n)
    if not run() or run().phase ~= 'rest' or run().index ~= round or run().asked ~= round then
        say(player, 'Too late: the next boss is here. No blessing this time.')
        return false
    end

    run().asked = nil
    if not n then
        tellAll('No blessing taken.%s', #run().blessed == 0 and string.format(' A full clear without any pays %d more marks.', pay(R.cleanMarks * modeOf(tierOf(run())).marks)) or '')
        return true
    end

    table.insert(run().blessed, n)
    for _, member in ipairs(present()) do
        bless(member)
    end

    tellAll('Blessing: %s! Until the run is over: %s.', R.blessings[n].name, R.blessings[n].text)
    linkshellAll('Blessing picked, %s: %s.', R.blessings[n].name, R.blessings[n].text)
    displayRest(R.blessings[n])
    return true
end

-- Which blessings help against which trick (names in R.blessings), for a hint before each fight
R.helps =
{
    charge = { 'Keen Eye' }, prayer = { 'Keen Eye' }, flurry = { 'Stone Skin', 'Kind Hands', 'Vigor' }, rage = { 'Stone Skin', 'Vigor' },
    helpers = { 'Tailwind', 'Fury' }, ward = { 'Battle Tempo' }, shell = { 'Wellspring' }, rise = { 'Fury', 'Battle Tempo' },
}
R.goodAgainst = function(boss, offered)
    local list = {}
    for _, n in ipairs(offered) do
        local fits = boss.tier == 'final' and R.blessings[n].again
        for _, trick in ipairs(boss.tricks) do
            for _, name in ipairs(R.helps[trick] or {}) do
                fits = fits or name == R.blessings[n].name
            end
        end

        if fits then
            list[#list + 1] = R.blessings[n].name
        end
    end

    return list
end

R.offerBlessings = function()
    local player = leader()
    local left, taken = {}, {}
    for _, n in ipairs(run().blessed) do
        taken[n] = true
    end

    for n in ipairs(R.blessings) do
        if not taken[n] then
            left[#left + 1] = n
        end
    end

    if not player or #left == 0 or R.blessingCount < 1 then
        return
    end

    local round, options, offered = run().index, {}, {}
    run().asked = round
    for _ = 1, math.min(R.blessingCount, #left) do
        local n = table.remove(left, math.random(1, #left))
        offered[#offered + 1] = n
        tellAll('%s: %s.', R.blessings[n].name, R.blessings[n].text)
        options[#options + 1] = { string.format('%s (%s)', R.blessings[n].name, R.blessings[n].short), function(p) R.takeBlessing(p, round, n) end }
    end

    options[#options + 1] = { 'None', function(p) R.takeBlessing(p, round, nil) end }
    show(player, { title = 'Pick a blessing', options = options })
    local boss = run().bosses[round]
    local good = R.goodAgainst(boss, offered)
    if #good > 0 then
        tellAll('Good against %s: %s.', boss.name, table.concat(good, ', '))
    end

    for _, other in ipairs(humansHere()) do
        if other:getID() ~= player:getID() then
            say(other, '%s picks the blessing.', player:getName())
        end
    end
end

-----------------------------------
-- Grades and the report
-----------------------------------
-- 1 (S) to 4 (C) for a run that is all done
R.gradeOf = function(theRun)
    local par = 0
    for _, boss in ipairs(theRun.bosses) do
        par = par + (boss.par or R.par[boss.tier])
    end

    par = par * modeOf(tierOf(theRun)).health * R.strengths[R.chosen('strength')]
    for n, grade in ipairs(R.grades) do
        if theRun.falls <= grade.falls and theRun.time <= par * grade.time then
            return n
        end
    end

    return #R.grades
end

local JOB_WORDS = {}
for word, id in pairs(xi.job) do
    if type(id) == 'number' and #word == 3 then
        JOB_WORDS[id] = word
    end
end

local function minutesOf(seconds)
    return string.format('%d:%02d', math.floor(seconds / 60), seconds % 60)
end

-- the run in a few lines, each short enough for the chat
R.reportLines = function(theRun)
    local lines = { string.format('Boss Rush %s, %s%s, strength %s, eased %d%%, squad: %s', R.VERSION, R.modes[tierOf(theRun)],
        theRun.practice and ' practice' or '', R.chosen('strength'), theRun.ease * R.settings.easeStep * 100 + 0.5, table.concat(theRun.squad or {}, ' ')) }
    for _, fight in ipairs(theRun.log) do
        lines[#lines + 1] = string.format('%s: %s, %s. Lowest HP: %s%s', fight.name, fight.how, minutesOf(fight.time), table.concat(fight.low, ' '),
            fight.falls > 0 and string.format('. Falls: %d', fight.falls) or '')
    end

    local names = {}
    for _, n in ipairs(theRun.blessed) do
        names[#names + 1] = R.blessings[n].name
    end

    if not theRun.practice then
        lines[#lines + 1] = string.format('%s. Fights %s, falls %d. Blessings: %s', theRun.grade and 'Grade ' .. R.grades[theRun.grade].name or 'Not cleared',
            minutesOf(theRun.time), theRun.falls, #names > 0 and table.concat(names, ', ') or 'none')
    end

    return lines
end

R.reports = R.reports or {} -- by character id, until the server stops
R.showReport = function(player)
    local mine  = run() and run().humans[player:getID()] and #run().log > 0 and run()
    local lines = mine and R.reportLines(mine) or R.reports[player:getID()]
    if not lines then
        say(player, 'No run to report yet. (It is kept until the server stops.)')
        return
    end

    for _, line in ipairs(lines) do
        player:printToPlayer(line, xi.msg.channel.SYSTEM_3)
    end
end

local function closeRun()
    if not run() then
        return
    end

    if #run().log > 0 then
        local lines = R.reportLines(run())
        for id in pairs(run().everyone) do
            R.reports[id] = lines
        end

        for _, player in ipairs(humansHere()) do
            say(player, 'See this run again with !bossrush report.')
        end
    end

    for id in pairs(run().humans) do
        local player = GetPlayerByID(id)
        if player then
            endKeepExp(player)
            unbless(player)
        end
    end

    removeHelpers()
    if run().fight and not run().fight.dead then
        removeMob(run().fight.id)
    end

    if run().fight and run().fight.twin and not run().fight.twin.dead then
        removeMob(run().fight.twin.id)
    end

    hideDisplay()
    local leaving = humansHere()
    R.run = nil
    for _, player in ipairs(leaving) do
        if player:isAlive() then
            sendHome(player)
        else
            R.fallen[player:getID()] = true -- goes home as soon as they are up: R.bringHome
        end
    end
end

-----------------------------------
-- How strong a boss is for the squad that came
-----------------------------------
local HEALERS = { [xi.job.WHM] = true, [xi.job.RDM] = true, [xi.job.SCH] = true }

-- count, average level, is there a healer
local function measure()
    local count, levels, hasHealer = 0, 0, false
    for _, member in ipairs(present()) do
        count  = count + 1
        levels = levels + member:getMainLvl()
        if HEALERS[member:getMainJob()] then
            hasHealer = true
        end
    end

    count = math.max(1, count)
    return count, levels > 0 and levels / count or 75, hasHealer
end

local function share(list, count)
    if count <= #list then
        return list[count]
    end

    return list[#list] + (count - #list) * 0.12
end

-- What a boss gets: level, HP and damage percent.
R.strength = function(boss, count, level, hasHealer, ease)
    local set    = R.settings
    local easing = 1 - clamp(ease, 0, set.easeMax) * set.easeStep
    local byLvl  = (clamp(level, 50, 75) / 75) ^ 1.8

    local health = boss.hp * set.health * share(R.healthFor, count) * byLvl * easing
    local damage = boss.damage * set.damage * share(R.damageFor, count) * easing
    if not hasHealer then
        damage = damage * 0.8
    end

    local strength = R.strengths[R.chosen('strength')]
    health = health * strength
    damage = damage * strength

    return math.floor(clamp(level, 50, 75) + 0.5) + boss.levels, math.floor(health), math.floor(damage)
end

-- Sets a mob's top HP. One modifier holds at most 32767, so a big boss gets its HP from up to three of them.
local function setHealth(mob, health, percent)
    local mods = { xi.mod.HP, xi.mod.BASE_HP, xi.mod.FOOD_HP }
    for _, mod in ipairs(mods) do
        mob:setMod(mod, 0)
    end

    mob:updateHealth()
    local missing = health - mob:getMaxHP()
    for _, mod in ipairs(mods) do
        local part = clamp(missing, -32000, 32000)
        mob:setMod(mod, part)
        missing = missing - part
    end

    mob:updateHealth()
    mob:setHP(math.max(1, math.floor(mob:getMaxHP() * percent / 100)))
end

-----------------------------------
-- Spawning
-----------------------------------
local function arenaZone()
    return GetZone(R.arena.zone)
end

-- Open ground the squad can walk to, about 16 yalms from where you arrive.
local function bossSpot(zone)
    local home = { x = R.arena.x, y = R.arena.y, z = R.arena.z }
    for _, step in ipairs({ { 16, 0 }, { 12, 12 }, { 12, -12 }, { 0, 16 }, { 0, -16 }, { -16, 0 }, { 8, 0 }, { 0, 8 } }) do
        local point = zone:findClosestNavPoint({ x = home.x + step[1], y = home.y, z = home.z + step[2] })
        -- (level with you: the map also knows the tops of rocks, and a boss put there stands inside the stone)
        if point and math.abs(point.y - home.y) < 1.5 and zone:canReach(home, point) then
            return point
        end
    end

    return { x = home.x + 6, y = home.y, z = home.z }
end

-- What every boss is made from: a plain enemy soldier (Savage_Hound_Condottiere). Not group 1 of GM_HOME: that is the
-- Garrison's fighter, who is on the players' side (a green name, and nobody can attack him).
-- The server looks it up by template since Forever v0.5.9, and by group number before that: both are given.
R.body = { group = 3738, zone = 86, template = 'Savage_Hound_Condottiere' }

-- The weapon damage on top of a boss's plain hits. It follows the damage percent (squad size, strength, easing).
local function setWeapon(mob, kind, level, damage)
    local might = R.might[kind.tier or 'helper']
    local extra = math.floor(might.weapon * math.min(1, level / 75) * damage / 150)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MODIFIER, extra)
    return extra
end

local function giveMight(mob, kind, level)
    local might = R.might[kind.tier or 'helper']
    local byLvl = math.min(1, level / 75)
    mob:setMod(xi.mod.ATT, math.floor(might.attack * R.settings.attack * byLvl))
    mob:setMod(xi.mod.ACC, math.floor(might.accuracy * byLvl))
    mob:setMod(xi.mod.DOUBLE_ATTACK, might.double)
    mob:setMod(xi.mod.TRIPLE_ATTACK, might.triple)
    mob:setMod(xi.mod.HASTE_MAGIC, might.haste * 100) -- (tricks use HASTE_ABILITY; Slow and Elegy take away from this one)
    mob:setMod(xi.mod.REGAIN, might.regain)
    if might.magic then
        mob:setMod(xi.mod.MACC, math.floor(might.magic * byLvl)) -- (the body is a fighter's and has no magic skill of its own)
        mob:setMobMod(xi.mobMod.NO_SPELL_COST, 1)
    end
end

-- A monster's model as the whole look, 20 bytes: kind (0 = a monster), model number, no equipment. The number alone is not
-- enough: the body above is a dressed person, the kind stays "person" and the game draws somebody in armor.
R.lookOf = function(model)
    return string.format('0x0000%02X%02X%s', model % 256, math.floor(model / 256), string.rep('0', 32))
end

-- An adventurer's look, dressed for the job by Forever's own crowds (level 75 gear). Without those: plain armor.
R.dress = function(kind)
    local crowds = xi.crowds
    if type(crowds) == 'table' and type(crowds.makeLook) == 'function' then
        local ok, look = pcall(crowds.makeLook, kind.race, kind.face, kind.job, 75)
        if ok and type(look) == 'string' and #look == 42 then
            return look
        end
    end

    return string.format('0x0100%02X%02X971028209730974097506C6100703E80', kind.face, kind.race)
end

local function makeMob(kind, at, level, health, damage, zone)
    local mob = (zone or arenaZone()):insertDynamicEntity({
        objtype               = xi.objType.MOB,
        name                  = kind.name,
        packetName            = kind.name,
        look                  = kind.race and R.dress(kind) or R.lookOf(kind.look),
        entityFlags           = kind.flags,
        modelSize             = kind.size,
        modelHitboxSize       = kind.hitbox and kind.hitbox / 10 or nil, -- (mobs.yaml counts tenths of a yalm, this call whole yalms)
        skillList             = kind.skills,
        x                     = at.x,
        y                     = at.y,
        z                     = at.z,
        rotation              = 128,
        allegiance            = xi.allegiance.MOB, -- an enemy: without this it takes the side of its group
        groupId               = R.body.group,     -- a plain fighter (sql/mob_groups.sql), dressed by the lines above
        groupZoneId           = R.body.zone,
        template              = R.body.template,  -- (v0.5.9 and newer: data/zones/everbloom_hollow/mobs.yaml)
        templateZone          = R.body.zone,
        minLevel              = level,
        maxLevel              = level,
        releaseIdOnDisappear  = true,
        onMobMobskillChoose   = kind.moves and function()
            R.chose = (R.chose or 0) + 1
            return kind.moves[math.random(1, #kind.moves)]
        end or nil,
        specialSpawnAnimation = false, -- (the special one leaves the scorpion and the demons in the ground)
    })

    if not mob then
        return nil
    end

    mob:setSpawn(at.x, at.y, at.z, 128)
    mob:spawn()
    mob:setAllegiance(xi.allegiance.MOB)
    mob:setMobMod(xi.mobMod.NO_DROPS, 1)
    mob:setMobMod(xi.mobMod.GIL_MAX, -1)
    mob:setMobMod(xi.mobMod.EXP_BONUS, -100)
    mob:setMobMod(xi.mobMod.NO_DESPAWN, 1)
    mob:setMobMod(xi.mobMod.NO_REST, 1)
    mob:setMobMod(xi.mobMod.NO_LINK, 1)
    mob:setMobMod(xi.mobMod.CHECK_AS_NM, 1)
    mob:setMobMod(xi.mobMod.CLAIM_TYPE, xi.claimType.NON_EXCLUSIVE)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, damage)
    giveMight(mob, kind, level)
    setWeapon(mob, kind, level, damage)
    setHealth(mob, health, 100)

    return mob
end

-- The bosses of one run. Those of the last run sit out, as long as enough others are left.
R.drawBosses = function()
    local picked, taken = {}, {}
    for _, tier in ipairs(R.draw) do
        local fresh, any = {}, {}
        for _, boss in ipairs(R.pool) do
            if boss.tier == tier and not taken[boss.name] then
                any[#any + 1] = boss
                if not (R.lastRun and R.lastRun[boss.name]) then
                    fresh[#fresh + 1] = boss
                end
            end
        end

        local from = #fresh > 0 and fresh or any
        if #from > 0 then
            local boss = from[math.random(1, #from)]
            taken[boss.name] = true
            picked[#picked + 1] = boss
        end
    end

    -- Now and then a rival squad in the place of a champion, never two runs in a row.
    local squads, places = {}, {}
    for _, squad in ipairs(R.rivals) do
        if not (R.lastRun and R.lastRun[squad.name]) then
            squads[#squads + 1] = squad
        end
    end

    for n, boss in ipairs(picked) do
        if boss.tier == 'champion' then
            places[#places + 1] = n
        end
    end

    if #squads > 0 and #places > 0 and math.random() < R.rivalChance then
        local place = places[math.random(1, #places)]
        local squad = squads[math.random(1, #squads)]
        taken[picked[place].name] = nil
        taken[squad.name] = true
        picked[place] = squad
    end

    R.lastRun = taken
    return picked
end

-- A boss as it is on Heroic (2, or left out) or Mythic (3). The one in the pool stays as it is.
R.harden = function(boss, tier)
    local mode = modeOf(tier or 2)
    local copy = {}
    for key, value in pairs(boss) do
        copy[key] = value
    end

    local own = (tier == 3 and boss.inMythic or boss.inHard) or {} -- (a boss may have its own)
    local soft = tier == 3 and R.mythicFor[boss.tier] or {}
    copy.hp     = boss.hp * (own.health or mode.health * (soft.health or 1))
    copy.damage = boss.damage * (own.damage or mode.damage * (soft.damage or 1))
    copy.helperHit = own.helperHit
    copy.levels = boss.levels + mode.levels
    copy.marks  = boss.marks * mode.marks
    copy.tricks = { unpack(boss.tricks) }
    copy.tricks[#copy.tricks + 1] = boss.hard
    copy.lively = tier == 3 and 2 or 1 -- (phase, call and last stand: R.planFor)
    if tier == 3 and not boss.squad then
        local knows = {}
        for _, name in ipairs(copy.tricks) do
            knows[name] = true
        end

        for _, name in ipairs(R.extraTricks) do
            if not knows[name] and name ~= (boss.phase and boss.phase.drop) then
                copy.tricks[#copy.tricks + 1] = name
                break
            end
        end
    end

    return copy
end

-- The two openers of a Mythic run as one fight. The first one leads it; whoever is left takes over (nextOfPair).
R.pairUp = function(one, two)
    local function part(boss)
        local copy = {}
        for key, value in pairs(boss) do
            copy[key] = value
        end

        copy.hp, copy.damage, copy.lively = boss.hp * R.pair.health, boss.damage * R.pair.damage, nil
        return copy
    end

    local lead = part(one)
    lead.twin  = part(two)
    lead.marks = one.marks + two.marks
    lead.par   = R.pair.par
    lead.both  = one.name .. ' and ' .. two.name
    return lead
end

-- The list of tricks of a boss, highest HP percent first.
R.planFor = function(boss)
    local plan = {}
    for _, name in ipairs(boss.tricks) do
        local at = #boss.tricks > 1 and R.mixedTricks[name].at or R.tricks[name].at
        for _, percent in ipairs(at) do
            plan[#plan + 1] = { name = name, at = percent }
        end
    end

    if boss.lively then
        if boss.phase then
            plan[#plan + 1] = { name = 'phase', at = 50 }
        end

        plan[#plan + 1] = { name = 'call', at = R.call.at }
        if boss.lively > 1 then
            plan[#plan + 1] = { name = 'call', at = R.call.more }
        end

        plan[#plan + 1] = { name = 'stand', at = R.stand.at }
    end

    table.sort(plan, function(a, b)
        return a.at > b.at
    end)

    return plan
end

local spawnRivals -- (below, with the rest of the rival squads)

-- What goes on in the fight with one boss: its plan, and what is written down for the report.
local function readyFight(mob, boss, mobLevel, damage, count)
    -- It waits until you attack, so take the time you need.
    mob:setMobMod(xi.mobMod.NO_AGGRO, 1)

    local fight =
    {
        id      = mob:getID(),
        count   = count,
        plan    = R.planFor(boss),
        helpers = {},
        low     = {}, -- by name: the lowest HP percent, the biggest loss between two looks, and the last look
        drop    = {},
        why = {},
        on      = {}, -- by name: how many looks found the boss on them
        looks   = 0,
        silent  = {}, -- by id: since when
        lying   = {}, -- by id: knocked out at the last look
        jobs    = {}, -- by name
        falls   = 0,
        last    = {},
        dead    = false,
    }

    -- Special moves go without the extra weapon damage: it comes off as one starts and back on as it ends.
    fight.arm = function()
        local percent = math.floor(damage * (fight.soft or 1)) -- (softer while it is after somebody who is not the tank)
        fight.bareTill = nil
        mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, percent)
        fight.weapon = setWeapon(mob, boss, mobLevel, percent)
    end

    fight.setDamage = function(percent)
        damage = percent
        fight.arm()
    end

    fight.arm()
    fight.hits = mob:getWeaponDmg()
    mob:addListener('WEAPONSKILL_STATE_ENTER', 'BOSS_RUSH_SKILL', function(mobArg, move)
        fight.bareTill = now() + 10
        mobArg:setMobMod(xi.mobMod.BASE_DAMAGE_MODIFIER, 0)
        showMove(move)
    end)

    mob:addListener('WEAPONSKILL_STATE_EXIT', 'BOSS_RUSH_SKILL_END', function()
        fight.arm()
    end)

    mob:addListener('DEATH', 'BOSS_RUSH_DEATH', function()
        fight.dead = true
    end)

    -- A short stun can come and go between two ticks of the clock, so it is noted the moment it lands.
    mob:addListener('EFFECT_GAIN', 'BOSS_RUSH_EFFECT', function(_, effect)
        local kind = effect:getEffectType()
        if fight.prayer and (kind == xi.effect.STUN or kind == xi.effect.SILENCE) then
            fight.prayer.stopped = true
        end

        if fight.charge and kind == xi.effect.STUN then
            fight.charge.stopped = true
        end

        if fight.call and kind == xi.effect.STUN then
            fight.call.stopped = true
        end
    end)

    return fight
end

local function spawnBoss()
    local boss = run().bosses[run().index]
    if boss.squad then
        spawnRivals(boss)
        return
    end

    local count, level, hasHealer = measure()
    local mobLevel, health, damage = R.strength(boss, count, level, hasHealer, run().ease)

    local mob = makeMob(boss, run().spot, mobLevel, health, damage)
    if not mob then
        tellAll('The boss could not appear (see the server log). The run is over; your marks are safe.')
        closeRun()
        return
    end

    local fight = readyFight(mob, boss, mobLevel, damage, count)
    if boss.twin then
        local two = boss.twin
        local level2, health2, damage2 = R.strength(two, count, level, hasHealer, run().ease)
        local at    = { x = run().spot.x, y = run().spot.y, z = run().spot.z + 6 }
        local other = makeMob(two, arenaZone():findClosestNavPoint(at) or run().spot, level2, health2, damage2)
        if other then
            fight.twin = readyFight(other, two, level2, damage2, count)
            fight.paired, fight.twin.paired = true, true
            for _, what in ipairs({ 'low', 'drop', 'why', 'on', 'silent', 'lying', 'jobs', 'last' }) do
                fight.twin[what] = fight[what] -- (one squad, one report)
            end
        end
    end

    hideDisplay()
    R.chose = 0
    run().fight = fight
    run().phase = 'fight'
    tellAll('Boss %d of %d: %s! It waits for your first hit.', run().index, #run().bosses, boss.name)
    tellAll('%s', boss.intro)
    if fight.twin then
        tellAll('%s fights at its side! %s', boss.twin.name, boss.twin.intro)
        alert('Two at once!', 6)
    end
end

-----------------------------------
-- Tricks. Each one can be answered, and none can end a run by itself.
-----------------------------------
local function setGuard(mob, value)
    mob:setMod(xi.mod.UDMGPHYS, value)
    mob:setMod(xi.mod.UDMGRANGE, value)
end

-- For balancing: what happened, and at what HP of the boss.
local function note(fight, text, ...)
    fight.events = fight.events or {}
    if #fight.events < 20 then
        fight.events[#fight.events + 1] = string.format(text, ...) .. string.format(' at %d%%', fight.left or 100)
    end
end

-- A sign the squad's Rule Sets can read: an effect that does nothing on a monster, on the boss while it winds up
-- (COMMITMENT: "stun it now") or prays (DEDICATION: "stun or silence it now"). "Enemy has status ..." in a Gambits rule.
R.signs = { charge = xi.effect.COMMITMENT, prayer = xi.effect.DEDICATION }
local function showSign(mob, trick, seconds)
    mob:addStatusEffect(R.signs[trick], { power = 1, duration = seconds or R.tricks[trick].last + 5, origin = mob, icon = 0, silent = true })
end

local function hideSign(mob, trick)
    mob:delStatusEffectSilent(R.signs[trick])
end

-- Faster (hundredths of a percent) and stronger, on top of what it has. A flurry sets its own pace: it counts after that.
local function faster(mob, fight, haste)
    fight.haste = clamp((fight.haste or 0) + haste, 0, 4000)
    if not fight.flurry then
        mob:setMod(xi.mod.HASTE_ABILITY, fight.haste)
    end
end

local function stronger(mob, fight, percent)
    fight.attack = math.min(50, (fight.attack or 0) + percent)
    mob:setMod(xi.mod.ATTP, fight.attack)
end

-- One part of a boss's phase: what it changes from now on
local function change(mob, fight, boss, part)
    if part.haste then
        faster(mob, fight, part.haste)
    end

    if part.attack then
        stronger(mob, fight, part.attack)
    end

    if part.regain then
        fight.regain = (fight.regain or R.might[boss.tier].regain) + part.regain
        mob:setMod(xi.mod.REGAIN, fight.regain)
    end

    fight.phys, fight.magic = part.phys or 0, part.magic or 0
    setGuard(mob, fight.phys)
    mob:setMod(xi.mod.UDMGMAGIC, fight.magic)
    for n = #fight.plan, 1, -1 do
        if fight.plan[n].name == part.drop then
            table.remove(fight.plan, n)
        end
    end

    tellAll('%s %s', boss.name, part.say)
    alert(part.title, part.last or 6, boss.name)
    if part.trick then
        R.start[part.trick](mob, fight, boss)
    end
end

R.start =
{
    phase = function(mob, fight, boss)
        local part = boss.phase
        fight.shell, fight.wardTill = nil, nil -- (a guard that is up ends here)
        fight.air = part.last and { till = now() + part.last, later = part.later } or nil
        change(mob, fight, boss, part)
    end,

    -- It leaves the tank and goes for somebody else for a few seconds, hitting softer
    call = function(mob, fight, boss)
        local members = present()
        local tank    = R.tankOf(members)
        local others, most, alive = {}, 0, 0
        for _, member in ipairs(members) do
            most  = math.max(most, mob:getCE(member) + mob:getVE(member))
            alive = alive + (member:isAlive() and 1 or 0)
            if member:isAlive() and not (tank and member:getID() == tank:getID()) and mob:checkDistance(member) <= 25 then
                others[#others + 1] = member
            end
        end

        if not tank or alive < R.call.squad or #others == 0 then
            return -- (too few of you for it to be fair)
        end

        local prey = others[math.random(1, #others)]
        fight.call = { prey = prey, till = now() + R.call.last, hp = mob:getHP() }
        fight.soft = R.call.soft
        fight.arm()
        mob:setTP(0)
        mob:updateEnmity(prey)
        mob:setCE(prey, math.min(30000, math.floor(most * 1.3) + 1000))
        tellAll('%s turns on %s for %d seconds! Heal them, or break it off with a stun or a hard hit.', boss.name, prey:getName(), R.call.last)
        alert('Protect them!', R.call.last, prey:getName())
    end,

    stand = function(mob, fight, boss)
        fight.stand = { at = now() + R.stand.every, times = 0 }
        tellAll('%s makes a last stand! It gets stronger every %d seconds. Finish it!', boss.name, R.stand.every)
        alert('Finish it!', 6, boss.name)
    end,

    shell = function(mob, fight, boss)
        fight.shell = { step = 'shut', till = now() + R.tricks.shell.last }
        setGuard(mob, -5000)
        tellAll('%s is guarded! Physical damage is halved for %d seconds. Magic goes through.', boss.name, R.tricks.shell.last)
        alert('Use magic!', R.tricks.shell.last, boss.name)
    end,

    prayer = function(mob, fight, boss)
        fight.prayer = { till = now() + R.tricks.prayer.last, hp = mob:getHP() }
        showSign(mob, 'prayer')
        tellAll('%s begins to pray! Silence it, stun it or hit it hard within %d seconds.', boss.name, R.tricks.prayer.last)
        alert('Stun or silence!', R.tricks.prayer.last, boss.name)
    end,

    helpers = function(mob, fight, boss)
        local count  = fight.count >= 4 and 2 or 1
        local target = mob:getTarget() or humansHere()[1]
        local pos    = mob:getPos()
        for n = 1, count do
            local at     = arenaZone():findClosestNavPoint({ x = pos.x + (n == 1 and 3 or -3), y = pos.y, z = pos.z + 2 }) or pos
            local helper = makeMob(boss.helper, at, math.max(1, mob:getMainLvl() - 6),
                math.floor(mob:getMaxHP() * 0.08), math.floor(boss.damage * (boss.helperHit or 0.5) * share(R.damageFor, fight.count)))
            if helper then
                fight.helpers[#fight.helpers + 1] = helper:getID()
                if target then
                    helper:updateEnmity(target)
                end
            end
        end

        fight.helpersTill = now() + R.tricks.helpers.last
        tellAll('%s calls for help! The helpers run off after %d seconds.', boss.name, R.tricks.helpers.last)
        alert('Helpers coming!', 5)
    end,

    ward = function(mob, fight, boss)
        fight.wardTill = now() + R.tricks.ward.last
        mob:setMod(xi.mod.UDMGMAGIC, -5000)
        tellAll('%s is warded! Magic damage is halved for %d seconds. Weapons go through.', boss.name, R.tricks.ward.last)
        alert('Use weapons!', R.tricks.ward.last, boss.name)
    end,

    flurry = function(mob, fight, boss)
        fight.flurry = { step = 'fast', till = now() + R.tricks.flurry.last }
        mob:setMod(xi.mod.DOUBLE_ATTACK, 50)
        tellAll('%s attacks in a flurry for %d seconds!', boss.name, R.tricks.flurry.last)
        alert('Heal the tank!', R.tricks.flurry.last, boss.name)
    end,

    charge = function(mob, fight, boss)
        fight.charge = { till = now() + R.tricks.charge.last, hp = mob:getHP() }
        showSign(mob, 'charge')
        tellAll('%s winds up for something big! Stun it or hit it hard within %d seconds.', boss.name, R.tricks.charge.last)
        alert('Stun it now!', R.tricks.charge.last, boss.name)
    end,

    rise = function(mob, fight, boss)
        mob:setHP(math.floor(mob:getMaxHP() * R.tricks.rise.to / 100))
        tellAll('%s refuses to stay down and gets back up!', boss.name)
        alert('It gets back up!', 5)
    end,

    rage = function(mob, fight, boss)
        faster(mob, fight, 1500)
        stronger(mob, fight, 20)
        tellAll('%s goes berserk! It hits harder and faster until it falls.', boss.name)
        alert('Berserk!', 6, boss.name)
    end,
}

local function endSilence(fight, t)
    for _, member in ipairs(present()) do
        local id = member:getID()
        if not member:hasStatusEffect(xi.effect.SILENCE) then
            fight.silent[id] = nil
        elseif not fight.silent[id] then
            fight.silent[id] = t
        elseif t - fight.silent[id] >= R.silenceLast then
            fight.silent[id] = nil
            member:delStatusEffect(xi.effect.SILENCE)
        end
    end
end

local function watchTricks(mob, fight, boss)
    local t = now()
    endSilence(fight, t)

    if fight.bareTill and t >= fight.bareTill then
        fight.arm() -- a move that never said it ended
    end

    if fight.shell and t >= fight.shell.till then
        if fight.shell.step == 'shut' then
            fight.shell = { step = 'cracked', till = t + R.tricks.shell.crack }
            setGuard(mob, 2500)
            tellAll('The guard cracks! %s takes 25%% more physical damage for %d seconds.', boss.name, R.tricks.shell.crack)
            alert('Weapons now!', R.tricks.shell.crack)
        else
            fight.shell = nil
            setGuard(mob, fight.phys or 0)
        end
    end

    if fight.prayer then
        local lost   = (fight.prayer.hp - mob:getHP()) / mob:getMaxHP()
        local broken = fight.prayer.stopped or
            lost >= R.breakAt('prayer') or
            mob:hasStatusEffect(xi.effect.SILENCE) or
            mob:hasStatusEffect(xi.effect.STUN)

        if broken then
            fight.prayer = nil
            hideSign(mob, 'prayer')
            tellAll('The prayer is broken!')
            alert('Prayer broken!', 3)
        elseif t >= fight.prayer.till then
            fight.prayer = nil
            hideSign(mob, 'prayer')
            mob:setHP(math.min(mob:getMaxHP(), mob:getHP() + math.floor(mob:getMaxHP() * R.tricks.prayer.heal)))
            tellAll('%s finishes the prayer and heals.', boss.name)
            alert('It healed!', 3)
        end
    end

    if fight.wardTill and t >= fight.wardTill then
        fight.wardTill = nil
        mob:setMod(xi.mod.UDMGMAGIC, fight.magic or 0)
        tellAll('The ward fades.')
    end

    if fight.flurry and t >= fight.flurry.till then
        if fight.flurry.step == 'fast' then
            fight.flurry = { step = 'tired', till = t + R.tricks.flurry.tired }
            mob:setMod(xi.mod.DOUBLE_ATTACK, 0)
            mob:setMod(xi.mod.HASTE_ABILITY, -2500)
            tellAll('%s is worn out and slows down. Go!', boss.name)
            alert('Tired: attack!', R.tricks.flurry.tired)
        else
            fight.flurry = nil
            mob:setMod(xi.mod.DOUBLE_ATTACK, R.might[boss.tier].double)
            mob:setMod(xi.mod.HASTE_ABILITY, fight.haste or 0)
        end
    end

    if fight.charge then
        local lost = (fight.charge.hp - mob:getHP()) / mob:getMaxHP()
        if fight.charge.stopped or lost >= R.breakAt('charge') or mob:hasStatusEffect(xi.effect.STUN) then
            note(fight, 'wind-up %s', (fight.charge.stopped or mob:hasStatusEffect(xi.effect.STUN)) and 'stunned' or 'broken by damage')
            fight.charge = nil
            hideSign(mob, 'charge')
            mob:setTP(0)
            tellAll('The wind-up is broken!')
            alert('Wind-up broken!', 3)
        elseif t >= fight.charge.till then
            note(fight, 'wind-up not stopped')
            fight.charge = nil
            hideSign(mob, 'charge')
            mob:setTP(3000)
            tellAll('%s lets loose!', boss.name)
            alert('Big hit coming!', 4, boss.name)
        end
    end

    if fight.air and t >= fight.air.till then
        local later = fight.air.later
        fight.air = nil
        change(mob, fight, boss, later)
    end

    if fight.call then
        local call   = fight.call
        local broken = call.stopped or (call.hp - mob:getHP()) / mob:getMaxHP() >= R.call.breakAt
        if broken or t >= call.till or not call.prey:isAlive() then
            fight.call, fight.soft = nil, nil
            fight.arm()
            mob:lowerEnmity(call.prey, 75)
            note(fight, 'call %s', broken and 'broken off' or call.prey:isAlive() and 'outlasted' or 'ended in a fall')
            tellAll(broken and 'You broke it off! %s turns back to your tank.' or '%s turns back to your tank.', boss.name)
        end
    end

    if fight.stand and t >= fight.stand.at and fight.stand.times < R.stand.times then
        fight.stand.at, fight.stand.times = t + R.stand.every, fight.stand.times + 1
        faster(mob, fight, R.stand.haste)
        stronger(mob, fight, R.stand.attack)
    end

    if fight.helpersTill and t >= fight.helpersTill then
        fight.helpersTill = nil
        removeHelpers()
    end

    -- One new trick at a time: a big hit that skips past two of them doesn't set off both at once.
    -- (On Mythic, one that needs no stun may come on top of one that does.)
    -- (The change at half health and the last stand don't queue up behind the tricks: they come when it's time.)
    local place = 1
    for n, one in ipairs(fight.plan) do
        if mob:getHPP() <= one.at and (one.name == 'stand' or (one.name == 'phase' and not (fight.charge or fight.prayer or fight.call or (boss.phase.trick == 'flurry' and fight.flurry)))) then
            place = n
            if one.name == 'stand' then
                break
            end
        end
    end

    local coming = fight.plan[place]
    local hands  = coming and (coming.name == 'prayer' or coming.name == 'charge' or coming.name == 'call' or coming.name == 'phase')
    if
        coming and
        mob:getHPP() <= coming.at and
        (coming.name == 'stand' or not ((fight.prayer or fight.charge) and (hands or boss.lively ~= 2))) and
        not (fight.call and hands) and
        -- (never guarded against weapons and magic at once)
        not ((coming.name == 'shell' or coming.name == 'ward') and (fight.shell or fight.wardTill or fight.air)) and
        not (coming.name == 'phase' and boss.phase.trick == 'flurry' and fight.flurry) and
        not (coming.name == 'flurry' and fight.flurry) and
        not (coming.name == 'rage' and fight.flurry)
    then
        table.remove(fight.plan, place)
        note(fight, coming.name)
        R.start[coming.name](mob, fight, boss)
    end
end

-- More of the squad arrived in the middle of a fight: the boss grows to match and keeps its HP percent.
local function growWithSquad(mob, fight, boss)
    local count, level, hasHealer = measure()
    if count <= fight.count then
        return
    end

    local percent = mob:getHP() * 100 / mob:getMaxHP()
    local _, health, damage = R.strength(boss, count, level, hasHealer, run().ease)
    fight.count = count
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, damage)
    fight.setDamage(damage)
    setHealth(mob, health, percent)
    if fight.prayer then
        fight.prayer.hp = mob:getHP()
    end

    if fight.charge then
        fight.charge.hp = mob:getHP()
    end

    if fight.call then
        fight.call.hp = mob:getHP()
    end
end

-----------------------------------
-- Between the bosses
-----------------------------------
local function restore()
    for _, member in ipairs(present()) do
        if member:isAlive() then
            member:delStatusEffect(xi.effect.WEAKNESS)
            member:setHP(member:getMaxHP())
            member:setMP(member:getMaxMP())
        elseif member:isPC() and not member:hasRaiseTractorMenu() then
            member:sendRaise(3)
        end
    end
end

-- One second chance a run for every player: fall while others of the squad still fight, and you are offered a Raise. You
-- get up with most of your HP and without the weakness. (A Raise from your own healer doesn't use it up.)
R.secondChance = { hp = 75, mp = 50, clean = 10 }

local function secondChance(t)
    local others = false
    for _, member in ipairs(present()) do
        others = others or member:isAlive()
    end

    for _, player in ipairs(humansHere()) do
        local id     = player:getID()
        local chance = run().chances[id]
        if not chance then
            chance = { step = 'ready' }
            run().chances[id] = chance
        end

        if player:isAlive() then
            chance.told, chance.down = nil, nil
            if chance.step == 'offered' then
                chance.step = 'used'
                chance.till = t + R.secondChance.clean
                player:setHP(math.floor(player:getMaxHP() * R.secondChance.hp / 100))
                player:setMP(math.floor(player:getMaxMP() * R.secondChance.mp / 100))
                say(player, 'You are back in the fight! That was your second chance for this run.')
            end

            if chance.till and t <= chance.till then
                player:delStatusEffect(xi.effect.WEAKNESS) -- (it can land a moment after you are up)
            elseif chance.step == 'used' and not chance.again and hasBlessing('again') then
                chance.again = true
                chance.step  = 'ready'
            end
        elseif others then
            if chance.step == 'ready' and chance.down and not player:hasRaiseTractorMenu() then
                chance.step = 'offered'
                player:sendRaise(3)
                say(player, 'Second chance! Accept the Raise to get back into the fight (once a run). Do not go to your home point.')
            elseif chance.step == 'used' and not chance.told then
                chance.told = true
                say(player, 'Your second chance is used up. Stay here: your squad can still win this or raise you.')
            end

            chance.down = true -- (offered at the second look, when you really lie there)
        end
    end
end

-- The one who should hold the boss: by job, a player before a squad mate.
R.tankOf = function(members)
    for _, job in ipairs(R.tanks) do
        local found
        for _, member in ipairs(members) do
            if member:isAlive() and member:getMainJob() == job and (not found or (isHuman(member) and not isHuman(found))) then
                found = member
            end
        end

        if found then
            return found
        end
    end
end

local function holdTank(mob, fight)
    if fight and fight.call then
        return -- (it is after somebody else for a moment)
    end

    local members = present()
    local tank    = R.grip > 0 and R.tankOf(members)
    if not tank or tank:checkDistance(mob) > 20 then
        return
    end

    local ce, ve = mob:getCE(tank), mob:getVE(tank)
    if ce + ve <= 0 and not (fight and fight.paired) then
        return -- it has to earn the first of it (not from both of two)
    end

    local most = 0
    for _, member in ipairs(members) do
        if member:getID() ~= tank:getID() then
            most = math.max(most, mob:getCE(member) + mob:getVE(member))
        end
    end

    local want = math.floor(most * R.grip)
    if ce + ve <= 0 then -- (one of two that never noticed the tank: enmity only counts for somebody it knows)
        if not tank:isEngaged() or not fight.since then
            return
        end

        mob:updateEnmity(tank)
        ve   = mob:getVE(tank)
        want = math.max(want, most + 300)
    end

    if ce + ve < want then
        mob:setCE(tank, math.min(30000, want - ve)) -- 30000 is the most there is
        if want - ve > 30000 then
            for _, member in ipairs(members) do
                if member:getID() ~= tank:getID() and mob:getCE(member) + mob:getVE(member) > 0 then
                    mob:lowerEnmity(member, 20)
                end
            end
        end
    end
end

local function watchSquad(fight)
    for _, member in ipairs(present()) do
        if isHuman(member) and not member:isAlive() then
            fight.fell = true
        elseif isHuman(member) then
            fight.fell = nil -- (up again)
        end

        local name = member:getName()
        local percent = member:getHPP()
        local id = member:getID()
        if member:isAlive() then
            fight.lying[id] = nil
        elseif not fight.lying[id] then
            fight.lying[id] = true
            fight.falls = fight.falls + 1
            note(fight, '%s fell', name)
        end

        fight.jobs[name] = (JOB_WORDS[member:getMainJob()] or '?')
        fight.low[name] = math.min(fight.low[name] or 100, percent)
        local lost = (fight.last[name] or percent) - percent
        if lost > (fight.drop[name] or 0) then
            fight.drop[name] = lost
            fight.why[name]  = fight.move and now() <= fight.move.till and fight.move.title or nil -- (a move just before it)
        end

        fight.last[name] = percent
    end
end

-- For balancing: how long the fight took from the first hit, how low everybody got, and who the boss was on.
local function watch(mob, fight)
    if not fight.since and mob:getHP() < mob:getMaxHP() then
        fight.since = now()
    end

    fight.left = mob:getHPP()
    local target = fight.since and mob:getTarget()
    if target then
        local name = target:getName()
        fight.on[name] = (fight.on[name] or 0) + 1
        fight.looks    = fight.looks + 1
    end

    watchSquad(fight)
end
local function report(fight, boss, how)
    local lowest = {}
    for name, percent in pairs(fight.low) do
        lowest[#lowest + 1] = string.format('%s %d%%', fight.jobs[name], percent)
    end

    table.sort(lowest)
    local time = now() - (fight.since or now())
    run().time  = run().time + time
    run().falls = run().falls + fight.falls
    run().log[#run().log + 1] = { name = boss.both or boss.name, time = time, falls = fight.falls, low = lowest,
        how = how == 'beaten' and how or string.format('lost with %d%% left', fight.left or 100) }
    if not run().squad then
        run().squad = {}
        for _, member in ipairs(present()) do
            table.insert(run().squad, (JOB_WORDS[member:getMainJob()] or '?') .. member:getMainLvl())
        end
    end

    local lows = {}
    for name, percent in pairs(fight.low) do
        lows[#lows + 1] = string.format('%s %d%% (-%d%s)', name, percent, fight.drop[name] or 0, fight.why[name] and ' ' .. fight.why[name] or '')
    end

    local on = {}
    for name, times in pairs(fight.on) do
        on[#on + 1] = string.format('%s %d%%', name, math.floor(times * 100 / fight.looks + 0.5))
    end

    local blessed = {}
    for _, n in ipairs(run().blessed) do
        blessed[#blessed + 1] = R.blessings[n].name
    end

    table.sort(lows)
    table.sort(on)
    if fight.foes then
        local n = fight.counts
        print(string.format('[boss_rush] rivals: cures landed %d of %d, spells landed %d of %d, dives %d, raises %d. Order they fell: %s', n.cured, n.cures, n.hit, n.spells,
            n.dives, n.raises, table.concat(fight.order, ', ')))
    end

    print(string.format('[boss_rush] fight: %s %s after %d s, %d in the squad, weapon damage %d, moves picked %d. On: %s. Boss at %d%%. Lowest HP (biggest loss at once): %s. Blessings: %s. %s. Events: %s', boss.name, how,
        now() - (fight.since or now()), fight.count, fight.hits or 0, R.chose or 0, table.concat(on, ', '), fight.left or 100, table.concat(lows, ', '), #blessed > 0 and table.concat(blessed, ', ') or 'none',
        R.modes[tierOf(run())], fight.events and table.concat(fight.events, ', ') or 'none'))
end

local function addMarks(player, amount)
    local total = clamp(player:getCharVar(VAR.MARKS) + amount, 0, R.settings.marksCap)
    player:setCharVar(VAR.MARKS, total)
    return total
end

-- For lifetime_stats.lua (Wayfarer's STATS tab), when it is there: runs, bosses and clears; never practice.
local function count(player, what, value)
    if xi.lifeStats and not run().practice then
        pcall(xi.lifeStats.bossRush, player, what, run().isHard == true, value)
    end
end

-----------------------------------
-- Rival squads
-----------------------------------
local SPELLS =
{
    { single = { 'FIRE_II', 'BLIZZARD_II', 'THUNDER_II' }, all = { 'FIRAGA' } },                     -- for a small squad
    { single = { 'FIRE_III', 'BLIZZARD_III', 'THUNDER_III' }, all = { 'FIRAGA_II', 'BLIZZAGA_II' } },
}
local FOE_MOVES = { 248, 249, 252 } -- Grim Halo, Netherspikes, Dancing Chains: the moves a person's body can show
local ASLEEP    = { 'SLEEP_I', 'SLEEP_II', 'LULLABY' }

local function mobOf(foe)
    local mob = not foe.dead and foe.id and GetMobByID(foe.id)
    return mob and mob:isSpawned() and mob:isAlive() and mob or nil
end

local function foeOf(fight, job)
    for _, foe in ipairs(fight.foes) do
        if foe.kind.job == job then
            return foe, mobOf(foe)
        end
    end
end

local function helpless(mob)
    if mob:hasStatusEffect(xi.effect.STUN) then
        return true
    end

    for _, name in ipairs(ASLEEP) do
        if mob:hasStatusEffect(xi.effect[name]) then
            return true
        end
    end

    return false
end

local function living()
    local list = {}
    for _, member in ipairs(present()) do
        if member:isAlive() then
            list[#list + 1] = member
        end
    end

    return list
end

-- One of them is down: counted once, by the game's own word or by the clock, whichever comes first.
local function markDown(fight, foe)
    if foe.dead then
        return
    end

    foe.dead, foe.fellAt = true, now()
    fight.order[#fight.order + 1] = foe.kind.name
    for n = #fight.helpers, 1, -1 do -- its number may be given to another monster now
        if fight.helpers[n] == foe.id then
            table.remove(fight.helpers, n)
        end
    end
end

-- One of them comes out, with this much of its HP.
local function spawnFoe(fight, foe, percent)
    local kind, spot = foe.kind, run().spot
    local health = math.max(1, math.floor(fight.health * kind.part))
    local damage = math.floor(fight.damage * kind.hit)
    local at     = arenaZone():findClosestNavPoint({ x = spot.x + foe.dx, y = spot.y, z = spot.z + foe.dz })
    if not at or math.abs(at.y - spot.y) > 1.5 then
        at = spot
    end

    local mob = makeMob(kind, at, fight.level, health, damage)
    if not mob then
        return nil
    end

    local id = mob:getID()
    foe.id, foe.dead, foe.damage, foe.bareTill = id, false, damage, nil
    fight.helpers[#fight.helpers + 1] = id -- (taken away with the helpers when the run closes)
    mob:setHP(math.max(1, math.floor(mob:getMaxHP() * percent / 100)))
    if not fight.awake then
        mob:setMobMod(xi.mobMod.NO_AGGRO, 1)
    end

    mob:addListener('WEAPONSKILL_STATE_ENTER', 'BOSS_RUSH_SKILL', function(mobArg, move)
        foe.bareTill = now() + 10
        mobArg:setMobMod(xi.mobMod.BASE_DAMAGE_MODIFIER, 0)
        showMove(move)
    end)

    mob:addListener('WEAPONSKILL_STATE_EXIT', 'BOSS_RUSH_SKILL_END', function(mobArg)
        foe.bareTill = nil
        setWeapon(mobArg, kind, fight.level, foe.damage)
    end)

    mob:addListener('MAGIC_USE', 'BOSS_RUSH_CAST', function(_, target)
        if kind.job == 'WHM' and target then
            fight.counts.cured = fight.counts.cured + 1
            target:setHP(math.min(target:getMaxHP(), target:getHP() + math.floor(target:getMaxHP() * R.rivalRules.cure.heal)))
        elseif kind.job == 'BLM' then
            fight.counts.hit = fight.counts.hit + 1
        end
    end)

    mob:addListener('EFFECT_GAIN', 'BOSS_RUSH_EFFECT', function(_, effect)
        local what = effect:getEffectType()
        if what == xi.effect.STUN then
            foe.stunned = true
        elseif what == xi.effect.SILENCE then
            foe.hushed = true
        end
    end)

    mob:addListener('DEATH', 'BOSS_RUSH_DEATH', function()
        if foe.id == id then
            markDown(fight, foe)
        end
    end)

    return mob
end

spawnRivals = function(boss)
    local count, level, hasHealer = measure()
    local mobLevel, health, damage = R.strength(boss, count, level, hasHealer, run().ease)
    local t = now()
    local fight =
    {
        foes = {}, order = {}, counts = { cures = 0, cured = 0, spells = 0, hit = 0, dives = 0, raises = 0 },
        count = count, level = mobLevel, health = health, damage = damage, hits = damage,
        helpers = {}, low = {}, drop = {}, why = {}, on = {}, looks = 0, silent = {}, lying = {}, jobs = {}, falls = 0, last = {}, dead = false,
    }

    for n, kind in ipairs(boss.squad) do
        local copy = {}
        for key, value in pairs(kind) do
            copy[key] = value
        end

        copy.skills = 115 -- (Fomor, a list both of the server's tables have)
        copy.moves  = FOE_MOVES
        local foe = { kind = copy, dx = n % 2 == 1 and 0 or 4, dz = (n - 2.5) * 3 }
        fight.foes[n] = foe
        if not spawnFoe(fight, foe, 100) then
            for _, id in ipairs(fight.helpers) do
                removeMob(id)
            end

            tellAll('The rival squad could not appear (see the server log). The run is over; your marks are safe.')
            closeRun()
            return
        end
    end

    hideDisplay()
    R.chose     = 0
    run().fight = fight
    run().phase = 'fight'
    fight.cureAt, fight.spellAt, fight.diveAt = t, t, t
    tellAll('Boss %d of %d: %s, a rival squad! They wait for your first hit.', run().index, #run().bosses, boss.name)
    tellAll('%s', boss.intro)
end

-- The first hit on one of them brings them all.
local function wake(fight, target)
    local t = now()
    fight.awake, fight.since = true, t
    local first = R.rivalRules.first
    fight.cureAt, fight.spellAt, fight.diveAt = t + first.cure, t + first.spell, t + first.dive
    for _, foe in ipairs(fight.foes) do
        local mob = mobOf(foe)
        if mob then
            mob:setMobMod(xi.mobMod.NO_AGGRO, 0)
            mob:updateEnmity(target)
            if mob:getCE(target) + mob:getVE(target) <= 0 then
                mob:setCE(target, 1) -- (so that the tank's grip works from the start)
            end
        end
    end
end

-- Sleep and Silence work on them, but not for long.
local function shakeOff(foe, mob, t)
    foe.held = foe.held or {}
    for _, name in ipairs({ 'SILENCE', unpack(ASLEEP) }) do
        local effect = xi.effect[name]
        if not mob:hasStatusEffect(effect) then
            foe.held[name] = nil
        elseif not foe.held[name] then
            foe.held[name] = t
        elseif t - foe.held[name] >= R.rivalRules.sleep then
            foe.held[name] = nil
            mob:delStatusEffect(effect)
        end
    end
end

local function busy(mob)
    return helpless(mob) or mob:hasStatusEffect(xi.effect.SILENCE) or mob:getCurrentAction() == xi.action.category.MAGIC_CASTING
end

local function castCure(fight, t)
    local foe, mob = foeOf(fight, 'WHM')
    if not mob or t < fight.cureAt or fight.raise or busy(mob) then
        return
    end

    local weakest
    for _, other in ipairs(fight.foes) do
        local friend = mobOf(other)
        if friend and friend:getHPP() <= 85 and mob:checkDistance(friend) <= 20 and (not weakest or friend:getHPP() < weakest:getHPP()) then
            weakest = friend
        end
    end

    if weakest then
        fight.cureAt = t + R.rivalRules.cure.every
        fight.counts.cures = fight.counts.cures + 1
        tellAll('%s casts a cure! Stun or silence stops it.', foe.kind.name)
        alert('Stop the cure!', 4, foe.kind.name)
        showSign(mob, 'prayer', 3) -- (for the squad's stuns and silences: the cast takes 2.5 seconds)
        mob:castSpell(xi.magic.spell.CURE_III, weakest)
    end
end

local function castSpell(fight, t)
    local foe, mob = foeOf(fight, 'BLM')
    if not mob or t < fight.spellAt or busy(mob) then
        return
    end

    local near = {}
    for _, member in ipairs(living()) do
        if mob:checkDistance(member) <= 20 then
            near[#near + 1] = member
        end
    end

    if #near == 0 then
        return
    end

    fight.spellAt = t + R.rivalRules.spell.every
    fight.counts.spells = fight.counts.spells + 1
    local list   = SPELLS[fight.count >= 4 and 2 or 1]
    local forAll = fight.counts.spells % 3 == 0
    local names  = forAll and list.all or list.single
    local target = forAll and mob:getTarget() or near[math.random(1, #near)]
    tellAll(forAll and '%s casts at everybody around %s!' or '%s aims a spell at %s.', foe.kind.name, target:getName())
    if forAll then
        alert('Big spell coming', 4, foe.kind.name)
    end

    mob:castSpell(xi.magic.spell[names[math.random(1, #names)]], target)
end

local function dive(fight, t, tank)
    local foe, mob = foeOf(fight, 'THF')
    if foe.dive then
        local prey = foe.dive.prey
        if not mob or foe.stunned or t >= foe.dive.till or not prey:isAlive() then
            if mob then
                hideSign(mob, 'charge')
                mob:lowerEnmity(prey, 75)
                tellAll('%s turns back to your tank.', foe.kind.name)
            end

            foe.dive = nil
        end

        return
    end

    if not mob or not tank or t < fight.diveAt or helpless(mob) then
        return
    end

    local others, most = {}, 0
    for _, member in ipairs(living()) do
        most = math.max(most, mob:getCE(member) + mob:getVE(member))
        if member:getID() ~= tank:getID() and mob:checkDistance(member) <= 25 then
            others[#others + 1] = member
        end
    end

    if #others == 0 then
        return
    end

    local prey = others[math.random(1, #others)]
    fight.diveAt = t + R.rivalRules.dive.every
    fight.counts.dives = fight.counts.dives + 1
    foe.stunned = nil
    foe.dive = { prey = prey, till = t + R.rivalRules.dive.last }
    mob:updateEnmity(prey)
    mob:setCE(prey, math.min(30000, math.floor(most * 1.3) + 1000))
    tellAll('%s slips past your tank and goes for %s! A stun stops it.', foe.kind.name, prey:getName())
    showSign(mob, 'charge', R.rivalRules.dive.last)
    alert('Stun the thief!', R.rivalRules.dive.last, foe.kind.name)
end

-- Heroic and Mythic: the healer brings one of the fallen back, once.
local function raiseFallen(fight, t)
    local foe, mob = foeOf(fight, 'WHM')
    local rule = R.rivalRules.raise
    if fight.raise then
        local lost = mob and (fight.raise.hp - mob:getHP()) / mob:getMaxHP() or 1
        if not mob or lost >= rule.breakAt or foe.stunned or foe.hushed or helpless(mob) or mob:hasStatusEffect(xi.effect.SILENCE) then
            if mob then
                hideSign(mob, 'charge')
                hideSign(mob, 'prayer')
            end

            fight.raise = nil
            tellAll('The Raise is broken!')
            alert('Raise broken!', 3)
        elseif t >= fight.raise.till then
            local back = fight.raise.foe
            fight.raise = nil
            hideSign(mob, 'charge')
            hideSign(mob, 'prayer')
            local risen = spawnFoe(fight, back, rule.hp)
            local target = mob:getTarget() or living()[1]
            if risen and target then
                fight.counts.raises = fight.counts.raises + 1
                risen:updateEnmity(target)
                risen:setCE(target, 1)
                tellAll('%s is back on their feet!', back.kind.name)
            end
        end

        return
    end

    if not run().isHard or fight.raised or not mob or busy(mob) then
        return
    end

    for _, other in ipairs(fight.foes) do
        if other.dead and t - other.fellAt >= rule.after then
            fight.raised = true
            foe.stunned, foe.hushed = nil, nil
            fight.raise = { foe = other, till = t + rule.last, hp = mob:getHP() }
            showSign(mob, 'charge', rule.last + 1)
            showSign(mob, 'prayer', rule.last + 1) -- (a Silence stops it too)
            tellAll('%s begins to raise %s! Stun or silence stops it, and so does hitting hard.', foe.kind.name, other.kind.name)
            alert('Stop the Raise!', R.rivalRules.raise.last, foe.kind.name)
            return
        end
    end
end

local function guardRivals(fight)
    local _, knight = foeOf(fight, 'PLD')
    local up = knight and not helpless(knight)
    for _, foe in ipairs(fight.foes) do
        local mob = mobOf(foe)
        if mob then
            local covered = up and mob:getID() ~= knight:getID() and mob:checkDistance(knight) <= R.rivalRules.near
            mob:setMod(xi.mod.DMG, covered and math.floor(-10000 * R.rivalRules.guard) or 0)
        end
    end
end

-- More of your squad came: they grow to match, and each keeps its HP percent.
local function growRivals(fight, boss)
    local count, level, hasHealer = measure()
    if count <= fight.count then
        return
    end

    local _, health, damage = R.strength(boss, count, level, hasHealer, run().ease)
    fight.count, fight.health, fight.damage, fight.hits = count, health, damage, damage
    for _, foe in ipairs(fight.foes) do
        local mob = mobOf(foe)
        if mob then
            local percent = mob:getHP() * 100 / mob:getMaxHP()
            foe.damage = math.floor(damage * foe.kind.hit)
            mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, foe.damage)
            setWeapon(mob, foe.kind, fight.level, foe.damage)
            setHealth(mob, math.max(1, math.floor(health * foe.kind.part)), percent)
        end
    end

    if fight.raise then
        local _, healer = foeOf(fight, 'WHM')
        fight.raise.hp = healer and healer:getHP() or 0
    end
end

-- One look at the fight, about every two seconds. true: all of them are down.
local function watchRivals(fight, boss)
    local t, up, hp, last, first = now(), 0, 0, nil, nil
    for _, foe in ipairs(fight.foes) do
        local mob = mobOf(foe)
        if not foe.dead and not mob then
            local body = foe.id and GetMobByID(foe.id)
            if body and body:isSpawned() then
                markDown(fight, foe) -- no HP left, but the game has not said so yet. It is not missing: never bring it back!
            else
                print(string.format('[boss_rush] rivals: %s vanished at %d%% and is brought back', foe.kind.name, math.ceil(foe.percent or 100)))
                mob = spawnFoe(fight, foe, foe.percent or 100)
            end
        end

        if mob then
            foe.percent = mob:getHP() * 100 / mob:getMaxHP()
            up, last = up + 1, foe
            hp = hp + foe.percent * foe.kind.part
            local target = mob:getTarget()
            if target then
                first = first or target
                if fight.awake then
                    local name = target:getName()
                    fight.on[name] = (fight.on[name] or 0) + 1
                    fight.looks    = fight.looks + 1
                end
            end

            if foe.percent < 100 then
                first = first or living()[1]
            end

            if foe.bareTill and t >= foe.bareTill then -- a move that never said it ended
                foe.bareTill = nil
                setWeapon(mob, foe.kind, fight.level, foe.damage)
            end

            shakeOff(foe, mob, t)
        end
    end

    fight.left = math.ceil(hp)
    watchSquad(fight)
    if up == 0 then
        if fight.raise then
            fight.raise = nil
        end

        return true
    end

    local members = present()
    local tank = R.tankOf(members)
    if not fight.awake then
        if (first or #fight.order > 0) and (tank or first or living()[1]) then
            wake(fight, tank or first or living()[1])
            displayFight()
        end

        return false
    end

    growRivals(fight, boss)
    guardRivals(fight)
    raiseFallen(fight, t)
    castCure(fight, t)
    castSpell(fight, t)
    dive(fight, t, tank)
    for _, foe in ipairs(fight.foes) do
        local mob = mobOf(foe)
        if mob and not foe.dive then
            holdTank(mob)
        end

        foe.stunned = foe.dive and foe.stunned or nil
    end

    if up == 1 and not fight.lastStand then
        fight.lastStand = true
        local mob = mobOf(last)
        if mob then
            mob:setMod(xi.mod.HASTE_ABILITY, R.rivalRules.last)
            tellAll('Only %s is left, at %d%% HP, and fights harder!', last.kind.name, math.ceil(last.percent))
            fight.remindAt = t + R.rivalRules.remind
        end
    elseif up == 1 and t >= (fight.remindAt or t) then
        fight.remindAt = t + R.rivalRules.remind
        linkshellAll('%s is still standing!', last.kind.name)
        tellAll('Not over yet: %s is still standing, at %d%% HP.', last.kind.name, math.ceil(last.percent))
    end

    return false
end

local function onBossDown()
    local boss = run().bosses[run().index]
    report(run().fight, boss, 'beaten')
    hideDisplay()
    removeHelpers()
    run().fight = nil

    if run().practice then
        tellAll('%s falls! That was practice, so no marks. You go back in 20 seconds.', boss.name)
        restore()
        run().phase = 'done'
        run().till  = now() + 20
        return
    end

    for _, player in ipairs(humansHere()) do
        local marks = pay(boss.marks)
        say(player, '%s falls! +%d Relic Mark%s (you have %d).', boss.both or boss.name, marks, marks == 1 and '' or 's', addMarks(player, marks))
        count(player, 'down', boss.name)
    end

    restore()
    if run().index >= #run().bosses then
        local grade = R.gradeOf(run())
        local times = modeOf(tierOf(run())).marks
        local extra = pay(R.grades[grade].marks * times)
        local clean = #run().blessed == 0 and pay(R.cleanMarks * times) or 0
        run().grade = grade
        for _, player in ipairs(humansHere()) do
            say(player, 'Grade %s! All fights in %s, %s.', R.grades[grade].name, minutesOf(run().time),
                run().falls == 0 and 'nobody fell' or string.format('%d fall%s', run().falls, run().falls == 1 and '' or 's'))
            if extra > 0 then
                say(player, 'Grade %s pays %d more: you have %d.', R.grades[grade].name, extra, addMarks(player, extra))
            end

            if clean > 0 then
                say(player, 'No blessings all run: %d more marks, you have %d.', clean, addMarks(player, clean))
            end

            local job = player:getMainJob()
            if R.settings.firstJob > 0 and JOB_NAMES[job] and not R.jobDone(player, job) then
                player:setCharVar(VAR.JOBS, bit.bor(player:getCharVar(VAR.JOBS), bit.lshift(1, job)))
                say(player, 'Your first full clear as %s: %d more marks, you have %d.', JOB_NAMES[job], R.settings.firstJob, addMarks(player, R.settings.firstJob))
            end

            local best = ({ VAR.BEST, VAR.BEST_HARD, VAR.BEST_MYTHIC })[tierOf(run())] -- (4 = S, 0 = none yet)
            local opens = tierOf(run()) + 1
            local shut  = R.modes[opens] and not R.isOpen(player, opens)
            player:setCharVar(VAR.CLEARS, player:getCharVar(VAR.CLEARS) + 1)
            if #R.grades + 1 - grade > player:getCharVar(best) then
                player:setCharVar(best, #R.grades + 1 - grade)
            end

            if shut and R.isOpen(player, opens) then
                say(player, '%s is open for you now!', R.modes[opens])
            end

            player:setCharVar(VAR.EASE, 0)
            count(player, 'clear', now() - run().openedAt)
            say(player, 'All five are down! That is clear number %d. You go back in 20 seconds.', player:getCharVar(VAR.CLEARS))
        end

        run().phase = 'done'
        run().till  = now() + 20
        return
    end

    run().index = run().index + 1
    run().phase = 'rest'
    run().till  = now() + R.settings.restSeconds
    tellAll('Rest: everyone is healed. %s comes in %d seconds.', run().bosses[run().index].name, R.settings.restSeconds)
    linkshellAll('Next: %s, in %d seconds.', run().bosses[run().index].name, R.settings.restSeconds)
    displayRest()
    local coming = run().bosses[run().index]
    tellAll('Coming up: %s', coming.intro)
    R.offerBlessings()
end

local function onWipe()
    report(run().fight, run().bosses[run().index], 'won')
    hideDisplay()
    removeHelpers()
    removeMob(run().fight.id)
    removeTwin(run().fight)
    run().fight = nil
    run().phase = 'lost'
    run().till  = now() + 60

    for _, player in ipairs(humansHere()) do
        if run().practice then
            say(player, 'Your squad has fallen. It was only practice.')
        else
            player:setCharVar(VAR.EASE, clamp(player:getCharVar(VAR.EASE) + 1, 0, R.settings.easeMax))
            say(player, 'Your squad has fallen. You keep every mark you earned, and the next run is a little easier.')
        end

        say(player, 'Accept the Raise: you go back in up to 60 seconds.')
    end

    restore()
end

-----------------------------------
-- Two openers at once (Mythic)
-----------------------------------
-- The other one: it joins with your first hit on either, and has its own tricks.
local function watchTwin(mob, fight, boss)
    local twin = fight.twin
    if not twin then
        return
    end

    local other = GetMobByID(twin.id)
    if twin.dead or not other or not other:isSpawned() then
        fight.twin = nil
        tellAll('%s falls! %s fights on alone, and faster.', boss.twin.name, boss.name)
        alert('One left!', 4, boss.name)
        faster(mob, fight, R.pair.alone)
        return
    end

    if not twin.since and (fight.since or other:getHP() < other:getMaxHP()) then
        twin.since, fight.since = now(), fight.since or now()
        local target = mob:getTarget() or other:getTarget() or humansHere()[1]
        for _, one in ipairs({ mob, other }) do
            if target and not one:getTarget() then
                one:updateEnmity(target)
            end
        end
    end

    if other:isAlive() then
        growWithSquad(other, twin, boss.twin)
        holdTank(other, twin)
        watchTricks(other, twin, boss.twin)
    end
end

-- The one who led the fight is down and the other still stands: it takes over the fight, the marks and the report.
local function nextOfPair(fight)
    local twin, boss = fight.twin, run().bosses[run().index]
    local other = twin and GetMobByID(twin.id)
    fight.twin  = nil
    if not twin or twin.dead or not other or not other:isSpawned() then
        return false
    end

    local rest = {}
    for key, value in pairs(boss.twin) do
        rest[key] = value
    end

    rest.marks, rest.par, rest.both = boss.marks, boss.par, boss.both
    twin.since, twin.looks, twin.falls = fight.since, fight.looks, fight.falls
    twin.events = fight.events or twin.events
    for _, id in ipairs(fight.helpers) do
        twin.helpers[#twin.helpers + 1] = id
    end

    run().bosses[run().index] = rest
    run().fight = twin
    tellAll('%s falls! %s fights on alone, and faster.', boss.name, rest.name)
    alert('One left!', 4, rest.name)
    faster(other, twin, R.pair.alone)
    return true
end

-----------------------------------
-- The clock, about every two seconds
-----------------------------------
local phases =
{
    arrive = function(t)
        local missing = 0
        for id in pairs(run().humans) do
            local player = GetPlayerByID(id)
            if player then
                for _, member in ipairs(companyOf(player)) do
                    if member:getZoneID() ~= R.arena.zone and (run().humans[member:getID()] or not isHuman(member)) then
                        missing = missing + 1
                    end
                end
            end
        end

        if #humansHere() > 0 and (t >= run().till or (missing == 0 and t >= run().openedAt + 10)) then
            spawnBoss()
        end
    end,

    fight = function(t)
        local fight = run().fight
        if fight.dead then
            if not nextOfPair(fight) then
                onBossDown()
            end

            return
        end

        if fight.foes and watchRivals(fight, run().bosses[run().index]) then
            fight.dead = true
            onBossDown()
            return
        end

        local standing = fight.id and GetMobByID(fight.id)
        if standing then
            watch(standing, fight)
        end

        local someoneStands = false
        for _, member in ipairs(present()) do
            if member:isAlive() then
                someoneStands = true
                break
            end
        end

        if not someoneStands then
            onWipe()
            return
        end

        secondChance(t)
        if fight.foes then
            endSilence(fight, t)
            displayFight()
            return
        end

        local mob = GetMobByID(fight.id)
        if not mob or not mob:isSpawned() then
            -- It vanished without dying: bring it back rather than paying for nothing.
            removeHelpers()
            removeTwin(fight)
            spawnBoss()
            return
        end

        if mob:isAlive() then
            local boss = run().bosses[run().index]
            growWithSquad(mob, fight, boss)
            holdTank(mob, fight)
            watchTricks(mob, fight, boss)
            watchTwin(mob, fight, boss)
            displayFight()
        end
    end,

    rest = function(t)
        restore()
        if t >= run().till then
            spawnBoss()
        end
    end,

    done = function(t)
        if t >= run().till then
            closeRun()
        end
    end,

    lost = function(t)
        local allUp = true
        for _, player in ipairs(humansHere()) do
            allUp = allUp and player:isAlive()
        end

        if t >= run().till or (allUp and t >= run().till - 50) then
            closeRun()
        end
    end,
}

R.tick = function()
    if not run() then
        return
    end

    local t = now()
    if #humansHere() > 0 then
        run().seenAt = t
    elseif t - run().seenAt > (run().phase == 'arrive' and 120 or 30) then
        local fight = run().fight
        if fight and not fight.dead then
            report(fight, run().bosses[run().index], 'left standing (everyone went home)')
            if fight.fell and not run().practice then
                -- Knocked out and back to the home point before the whole squad was down: that is a lost run too.
                for id in pairs(run().humans) do
                    local player = GetPlayerByID(id)
                    if player then
                        player:setCharVar(VAR.EASE, clamp(player:getCharVar(VAR.EASE) + 1, 0, R.settings.easeMax))
                        say(player, '%s won this time. You keep every mark you earned, and the next run is a little easier.', run().bosses[run().index].name)
                    end
                end
            end
        end

        closeRun() -- everyone left
        return
    end

    if t - run().openedAt > R.settings.runMinutes * 60 then
        tellAll('Time is up. You keep every mark you earned.')
        closeRun()
        return
    end

    if #humansHere() > 0 then
        keepExp()
        for _, member in ipairs(present()) do
            bless(member)
        end

        phases[run().phase](t)
    end
end

-----------------------------------
-- Starting
-----------------------------------
local function brennerIsOn()
    local match = xi.ballista and xi.ballista.match
    return match ~= nil and match.game ~= nil and match.game.zone == R.arena.zone
end

-- The Ballista bots keep a squad where it is while its leader stands on a match field, and this island is Brenner's. Not
-- while a run is on: then the squad follows as it does anywhere else.
R.letSquadIn = function()
    local ballista = xi.ballista
    if not ballista or not ballista.isField or ballista.isField == R.isField then
        return
    end

    local isField = ballista.isField
    R.isField = function(zoneId)
        if R.run and zoneId == R.arena.zone then
            return false
        end

        return isField(zoneId)
    end

    ballista.isField = R.isField
end

-- The other way round: no Brenner match while a run is on.
R.guardBrenner = function()
    local game = xi.ballista and xi.ballista.games and xi.ballista.games.brenner
    if not game or not game.whyClosed or game.bossRushAsked then
        return
    end

    local whyClosed = game.whyClosed
    game.bossRushAsked = true
    game.whyClosed = function(...)
        if R.run then
            return 'a Boss Rush is using the island'
        end

        return whyClosed(...)
    end
end

-- nil, or why this player cannot start now
R.whyNot = function(player)
    if run() then
        return 'a run is already on'
    elseif brennerIsOn() then
        return 'a Brenner match is using the island'
    elseif not arenaZone() then
        return 'the island (Abdhaljs Isle-Purgonorgo) is not running on this server'
    elseif player:isDead() then
        return 'you are knocked out'
    elseif player:getMainLvl() < R.settings.minLevel then
        return string.format('you must be level %d or higher', R.settings.minLevel)
    elseif player:isInEvent() then
        return 'finish the conversation you are in first'
    elseif player:isEngaged() or player:hasEnmity() then
        return 'you are in a fight'
    elseif player:getBattlefield() or player:getInstance() then
        return 'finish the battle you are in first'
    elseif player:inMogHouse() or bit.band(player:getZone():getTypeMask(), xi.zoneType.CITY) == 0 then
        return 'start from a city, outside your Mog House'
    end

    return nil
end

-- only: one boss of the pool, for practice. No marks, and it counts neither as a clear nor as a lost run.
R.begin = function(player, tier, only) -- (tier: 1 to 3; true is Heroic, as it was called with before 0.18.0)
    tier = tier == true and 2 or R.modes[tier] and tier or 1
    local isHard = tier > 1
    only   = type(only) == 'table' and only.tier and only or nil
    local why = R.whyNot(player)
    if why then
        say(player, 'Not now: %s.', why)
        return false
    end

    local bosses = only and { only } or R.drawBosses()
    if isHard then
        for n, boss in ipairs(bosses) do
            bosses[n] = R.harden(boss, tier)
        end

        if tier == 3 and not only and bosses[1].tier == 'opener' and bosses[2] and bosses[2].tier == 'opener' then
            bosses[1] = R.pairUp(bosses[1], table.remove(bosses, 2))
        end
    end

    local t = now()
    R.run =
    {
        phase    = 'arrive',
        index    = 1,
        bosses   = bosses,
        isHard   = isHard, -- (Heroic or Mythic)
        tier     = tier,
        practice = only ~= nil,
        humans   = {},
        chances  = {}, -- by id: the second chance (secondChance)
        kept     = {}, -- by id: how much "experience kept" was added (keepExp)
        leader   = player:getID(),
        everyone = {}, -- by id: who came, also when they have left (the report)
        blessed  = {}, -- numbers in R.blessings
        time     = 0,  -- seconds of fighting
        falls    = 0,
        log      = {}, -- one for each fight (report)
        ease     = only and 0 or player:getCharVar(VAR.EASE),
        openedAt = t,
        seenAt   = t,
        till     = t + R.settings.arriveSeconds,
        spot     = bossSpot(arenaZone()),
    }

    -- Other real players of the party come along when they stand in the same city. Squad mates follow by themselves.
    local place = 0
    for _, member in ipairs(companyOf(player)) do
        if
            isHuman(member) and
            member:getZoneID() == player:getZoneID() and
            member:getMainLvl() >= R.settings.minLevel and
            not member:isDead() and
            not member:isInEvent()
        then
            R.run.humans[member:getID()] = true
            R.run.everyone[member:getID()] = true
            count(member, 'run')
            keepBack(member)
            say(member, 'Off to the island%s. The first boss waits for your squad.', only and string.format(' to practice against %s%s, for no marks', only.name, isHard and ' on ' .. R.modes[tier] or '') or isHard and ' on ' .. R.modes[tier] or '')
            local shift = place
            member:timer(500, function(p)
                p:setPos(R.arena.x - shift, R.arena.y, R.arena.z, 0, R.arena.zone)
            end)
            place = place + 1
        elseif isHuman(member) and member:getID() ~= player:getID() then
            say(player, '%s stays behind: they must be in this city, level %d or higher, on their feet and not talking to anybody.', member:getName(), R.settings.minLevel)
        end
    end

    if next(R.run.humans) == nil then
        R.run = nil -- nobody could go: never leave an empty run on
        say(player, 'The run could not start. Try again in a moment.')
        return false
    end

    return true
end

R.leave = function(player)
    if player:getZoneID() ~= R.arena.zone then
        say(player, 'You are not in the arena.')
        return
    elseif player:isDead() then
        say(player, 'Accept a Raise first, or return to your home point.')
        return
    end

    if run() then
        endKeepExp(player)
        unbless(player)
        if run().shown then
            pcall(player.objectiveUtility, player) -- (with nothing: all of it goes; countdown(0) leaves a 000 standing)
        end

        run().humans[player:getID()] = nil
        if next(run().humans) == nil then
            if run().fight and not run().fight.dead then
                report(run().fight, run().bosses[run().index], 'left standing')
            end

            closeRun()
        end
    end

    if player:getCharVar(BACK.ZONE) ~= 0 then
        sendHome(player)
    end
end

-----------------------------------
-- The relic shop
-----------------------------------
-- The prices of the chosen grind.
R.costs = function()
    return R.prices[R.chosen('grind')]
end

-- Every relic in the inventory that can go up a stage: { name, stage, from, to, cost }
R.offersFor = function(player)
    local list = {}
    for _, relic in ipairs(R.relics) do
        for stage = 1, 4 do
            local from, to = relic[stage + 1], relic[stage + 2]
            if from and to and player:hasItem(from, xi.inv.INVENTORY) then
                list[#list + 1] = { name = relic[1], stage = stage, from = from, to = to, cost = R.costs()[stage] }
            end
        end
    end

    return list
end

R.upgrade = function(player, offer)
    -- Asked again here: the menu may have been open for a while.
    if player:getCharVar('RELIC_IN_PROGRESS') ~= 0 then
        say(player, 'Switchstix is still working on a relic of yours. Finish that one first.')
        return false
    elseif player:getCharVar(VAR.MARKS) < offer.cost then
        say(player, 'That takes %d marks. You have %d.', offer.cost, player:getCharVar(VAR.MARKS))
        return false
    elseif not player:hasItem(offer.from, xi.inv.INVENTORY) then
        say(player, 'The relic must be in your inventory.')
        return false
    elseif player:hasItem(offer.to) then
        say(player, 'You already have the next stage of that relic.')
        return false
    end

    for _, slot in ipairs({ xi.slot.MAIN, xi.slot.SUB, xi.slot.RANGED }) do
        if player:getEquipID(slot) == offer.from then
            say(player, 'Take the relic off first.')
            return false
        end
    end

    if player:getFreeSlotsCount() < 1 then
        say(player, 'You need one free inventory slot.')
        return false
    end

    -- The new one first, then the old one, then the marks: whatever fails, nothing is lost.
    if not player:addItem(offer.to) then
        say(player, 'The new relic could not be given. Nothing was taken.')
        return false
    end

    if not player:delItem(offer.from, 1) then
        player:delItem(offer.to, 1)
        say(player, 'The old relic could not be taken. No marks were used.')
        return false
    end

    local left = addMarks(player, -offer.cost)
    say(player, '%s: %s! You have %d marks left.', offer.name, offer.stage == 4 and 'finished' or string.format('now stage %d', offer.stage + 1), left)
    print(string.format('[boss_rush] %s upgraded %s from stage %d for %d marks', player:getName(), offer.name, offer.stage, offer.cost))
    return true
end

local function nothing()
end

R.shop = function(player)
    local offers = R.offersFor(player)
    if #offers == 0 then
        say(player, 'Bring a relic in your inventory. The first stage still comes from Dynamis.')
        return
    end

    local options = {}
    for _, offer in ipairs(offers) do
        options[#options + 1] =
        {
            string.format('%s %s: %d', offer.name, offer.stage == 4 and 'final' or string.format('st.%d', offer.stage + 1), offer.cost),
            function(p)
                show(p, {
                    title   = string.format('Spend %d marks on %s?', offer.cost, offer.name),
                    options =
                    {
                        { 'Yes', function(buyer) R.upgrade(buyer, offer) end },
                        { 'No', nothing },
                    },
                })
            end,
        }
    end

    options[#options + 1] = { 'Not now', nothing }
    show(player, { title = string.format('You have %d marks', player:getCharVar(VAR.MARKS)), options = options })
end

-----------------------------------
-- The armor shop
-----------------------------------
-- The relic armor of this player's current job that the player does not have: { name, item, cost }
R.armorFor = function(player)
    local list   = {}
    local set    = R.armor[player:getMainJob()]
    local prices = R.armorPrices[R.chosen('grind')]
    for slot = 1, 6 do
        local name = set and set[slot + 1] and string.format('%s %s', set[1], set[slot + 1])
        local item = name and (set.ids and set.ids[slot] or xi.item[keyOf(name)])
        if item and not player:hasItem(item) then
            list[#list + 1] = { name = name, item = item, cost = prices[slot] }
        end
    end

    return list
end

R.buyArmor = function(player, offer)
    if player:getCharVar(VAR.MARKS) < offer.cost then
        say(player, 'That takes %d marks. You have %d.', offer.cost, player:getCharVar(VAR.MARKS))
        return false
    elseif player:hasItem(offer.item) then
        say(player, 'You already have the %s.', offer.name)
        return false
    elseif player:getFreeSlotsCount() < 1 then
        say(player, 'You need one free inventory slot.')
        return false
    elseif not player:addItem(offer.item) then
        say(player, 'The %s could not be given. No marks were used.', offer.name)
        return false
    end

    say(player, '%s: yours! You have %d marks left.', offer.name, addMarks(player, -offer.cost))
    print(string.format('[boss_rush] %s bought %s for %d marks', player:getName(), offer.name, offer.cost))
    return true
end

R.armorShop = function(player)
    local offers = R.armorFor(player)
    if #offers == 0 then
        say(player, 'You have every piece of relic armor for this job. Change jobs to see another set.')
        return
    end

    local options = {}
    for _, offer in ipairs(offers) do
        options[#options + 1] =
        {
            string.format('%s: %d', offer.name, offer.cost),
            function(p)
                show(p, {
                    title   = string.format('Spend %d marks on the %s?', offer.cost, offer.name),
                    options =
                    {
                        { 'Yes', function(buyer) R.buyArmor(buyer, offer) end },
                        { 'No', nothing },
                    },
                })
            end,
        }
    end

    options[#options + 1] = { 'Not now', nothing }
    show(player, { title = string.format('You have %d marks', player:getCharVar(VAR.MARKS)), options = options })
end

R.tellMarks = function(player)
    say(player, 'You have %d Relic Marks and %d full clears.', player:getCharVar(VAR.MARKS), player:getCharVar(VAR.CLEARS))
    local function gradeWord(kept)
        return kept > 0 and R.grades[#R.grades + 1 - kept].name or 'none yet'
    end

    say(player, 'Best grade: Normal %s, Heroic %s, Mythic %s.', gradeWord(player:getCharVar(VAR.BEST)), gradeWord(player:getCharVar(VAR.BEST_HARD)), gradeWord(player:getCharVar(VAR.BEST_MYTHIC)))
    if R.settings.firstJob > 0 then
        local left = {}
        for job, name in ipairs(JOB_NAMES) do
            if jobOpen(job) and not R.jobDone(player, job) then
                left[#left + 1] = name
            end
        end

        if #left > 0 then
            say(player, 'First clear bonus, %d marks each, still open: %s.', R.settings.firstJob, table.concat(left, ' '))
        else
            say(player, 'You have had the first clear bonus on every job!')
        end
    end
end

-- Only the owner of the world changes its settings, not a co-op visitor.
local function mayChange(player)
    local coop = xi.coop
    return not (type(coop) == 'table' and type(coop.isGuest) == 'function' and coop.isGuest(player))
end

local notes =
{
    casual   = 'casual (20 clears)',
    normal   = 'normal (35 clears)',
    hardcore = 'hardcore (61 clears)',
    relaxed  = 'relaxed (75%)',
    standard = 'standard (100%)',
    tough    = 'tough (120%)',
    brutal   = 'brutal (140%)',
}

local titles = { grind = 'Relic grind', strength = 'Boss strength' }

local function pickSetting(which)
    return function(player)
        local option  = R.options[which]
        local options = {}
        local function add(text, number)
            options[#options + 1] =
            {
                text,
                function(p)
                    SetServerVariable(option.var, number)
                    say(p, '%s is now %s.%s', titles[which], notes[R.chosen(which)],
                        which == 'strength' and run() and ' It counts from the next boss on.' or '')
                    R.settingsMenu(p)
                end,
            }
        end

        for number, name in ipairs(option.list) do
            add(notes[name], number)
        end

        add('As in the file', 0)
        show(player, { title = string.format('%s: %s', titles[which], R.chosen(which)), options = options })
    end
end

R.settingsMenu = function(player)
    if not mayChange(player) then
        say(player, 'Only the owner of this world can change these.')
        return
    end

    show(player, {
        title   = 'Boss Rush settings',
        options =
        {
            { 'Boss strength: ' .. R.chosen('strength'), pickSetting('strength') },
            { 'Relic grind: ' .. R.chosen('grind'), pickSetting('grind') },
            { 'Done', nothing },
        },
    })
end

local function beginOn(tier)
    return function(player)
        if not R.isOpen(player, tier) then
            say(player, '%s opens after a full clear on %s.', R.modes[tier], R.modes[tier - 1])
            return false
        end

        return R.begin(player, tier)
    end
end

R.startMenu = function(player)
    local options, full = {}, { 10, 10 * R.settings.hardMarks, 10 * R.settings.mythicMarks }
    for tier, name in ipairs(R.modes) do
        options[tier] = { R.isOpen(player, tier) and string.format('%s (%d marks)', name, pay(full[tier])) or string.format('%s (clear %s first)', name, R.modes[tier - 1]), beginOn(tier) }
    end

    options[#options + 1] = { 'Not now', nothing }
    show(player, { title = 'Which run?', options = options })
end

-- practice is open on every difficulty
local function practiceOn(player, boss)
    local options = {}
    for tier, name in ipairs(R.modes) do
        options[tier] = { name, function(p) R.begin(p, tier, boss) end }
    end

    options[#options + 1] = { 'Not now', nothing }
    show(player, { title = boss.name, options = options })
end

R.practiceMenu = function(player)
    local function bosses(tier)
        return function(p)
            local options = {}
            for _, boss in ipairs(R.pool) do
                if boss.tier == tier then
                    options[#options + 1] =
                    {
                        boss.name,
                        function(q) practiceOn(q, boss) end,
                    }
                end
            end

            options[#options + 1] = { 'Not now', nothing }
            show(p, { title = 'Practice against?', options = options })
        end
    end

    show(player, {
        title   = 'Practice (no marks)',
        options =
        {
            { 'Openers', bosses('opener') },
            { 'Champions', bosses('champion') },
            { 'The last boss', bosses('final') },
            { 'A rival squad', function(p)
                practiceOn(p, R.rivals[math.random(1, #R.rivals)])
            end },
            { 'Not now', nothing },
        },
    })
end

R.menu = function(player)
    local options = {}
    if player:getZoneID() == R.arena.zone then
        options[1] = { 'Leave the arena', R.leave }
    else
        options[1] = { 'Start a run', R.startMenu }
        options[2] = { 'Practice one boss', R.practiceMenu }
    end

    options[#options + 1] = { 'Upgrade a relic', R.shop }
    options[#options + 1] = { 'Relic armor', R.armorShop }
    options[#options + 1] = { 'My marks', R.tellMarks }
    if mayChange(player) then
        options[#options + 1] = { 'Settings', R.settingsMenu }
    end

    options[#options + 1] = { 'Close', nothing }
    show(player, { title = 'Boss Rush', options = options })
end

-----------------------------------
-- A look at the bosses with a new form, without a run. Nobody can target them, they do nothing, and they are gone after
-- half a minute.
-----------------------------------
R.look = function(player)
    if not mayChange(player) then
        say(player, 'Only the owner of this world can do this.')
        return
    elseif run() then
        say(player, 'Not during a run.')
        return
    end

    local at, zone, shown = player:getPos(), player:getZone(), {}
    local function put(boss)
        local spot = { x = at.x + 10, y = at.y, z = at.z + (#shown - 2.5) * 8 }
        local mob  = makeMob(boss, zone:findClosestNavPoint(spot) or spot, 70, 1000, 1, zone)
        if mob then
            mob:setMobMod(xi.mobMod.NO_AGGRO, 1)
            mob:setMobMod(xi.mobMod.NO_MOVE, 1)
            mob:setUntargetable(true)
            shown[#shown + 1] = mob:getID()
        end
    end

    for _, boss in ipairs(R.pool) do
        if boss.new then
            put(boss)
        end
    end

    say(player, '%d figures are beside you for 30 seconds. Does each of them stand on the ground?', #shown)
    player:timer(30000, function()
        for _, id in ipairs(shown) do
            removeMob(id)
        end
    end)
end

-----------------------------------
-- Command, NPC and hooks
-----------------------------------
local function squadMenu(player)
    if R.squadMenu then
        R.squadMenu(player)
    else
        say(player, 'The squad part (boss_rush_squads.lua) is not installed on this server.')
    end
end

local words = { squad = squadMenu, start = beginOn(1), hard = beginOn(2), heroic = beginOn(2), mythic = beginOn(3), settings = R.settingsMenu, shop = R.shop, armor = R.armorShop, marks = R.tellMarks, leave = R.leave, look = R.look, report = R.showReport, practice = R.practiceMenu }

local command = { cmdprops = { permission = 0, parameters = 's' } }
command.onTrigger = function(player, word)
    local act = words[string.lower(tostring(word or ''))] or R.menu
    local ok, err = pcall(act, player)
    if not ok then
        print('[boss_rush] command failed: ' .. tostring(err))
        say(player, 'That did not work (see the server log).')
    end
end

R.command = command
xi.module.registerCommand('bossrush', command)

m:addOverride('xi.zones.RuLude_Gardens.Zone.onInitialize', function(zone)
    super(zone)

    local ok, err = pcall(function()
        local at = zone:findClosestNavPoint({ x = 4, y = 3, z = -9 }) or { x = 4, y = 3, z = -9 }
        zone:insertDynamicEntity({
            objtype    = xi.objType.NPC,
            name       = 'BossRushMarshal',
            packetName = 'Rush Marshal',
            look       = '0x0100020500101120003000400050006000700000',
            x          = at.x,
            y          = at.y,
            z          = at.z,
            rotation   = 192,
            widescan   = 1,
            onTrigger  = function(player, npc)
                R.menu(player)
            end,
        })
    end)

    if not ok then
        print('[boss_rush] the Rush Marshal could not be placed: ' .. tostring(err))
    end
end)

m:addOverride('xi.server.onTimeServerTick', function(...)
    local result = super(...)

    local ok, err = pcall(function()
        R.guardBrenner()
        R.letSquadIn()
        R.bringHome()
        R.tick()
    end)
    if not ok and now() >= (R.errorAt or 0) then
        R.errorAt = now() + 30
        print('[boss_rush] ' .. tostring(err))
    end

    return result
end)

m:addOverride('xi.player.onGameIn', function(player, firstLogin, zoning)
    super(player, firstLogin, zoning)

    if isBot(player:getID()) or player:getCharVar(BACK.ZONE) == 0 then
        return
    end

    if player:getZoneID() ~= R.arena.zone then
        clearBack(player) -- went home another way
    elseif not (run() and run().humans[player:getID()]) then
        -- Left on the island by a restart.
        player:timer(5000, function(p)
            if p:isAlive() then
                sendHome(p)
            elseif p:getZoneID() == R.arena.zone then
                R.fallen[p:getID()] = true
            end
        end)
    end
end)

return m
