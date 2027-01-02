# Boss Rush for XI: Forever Offline (public test)

Five named bosses back to back with your squad. Each has tricks you have to stun, silence or outlast. Kills pay **Relic Marks**, which buy relic weapon upgrades and relic armor.

> Version 0.18.3, tested on XI: Forever Offline v0.5.9, v0.5.10, v0.5.11. Played on a live server by one squad at level 75: full clears on Normal and Heroic. On Mythic they beat the two openers and lost to a champion, so champions and the Duke are softer there since 0.18.2. Nobody has cleared Mythic yet.

**This is a public test.** The fights work, but they've only been balanced around one player and one squad, so I need to hear how they go for you. Back up your world before you turn it on, and see **Feedback** below.

## How a run goes

- You need level 70 or higher. Talk to the **Rush Marshal** in Ru'Lude Gardens, or type `!bossrush` in any city.
- You and your squad go to Abdhaljs Isle-Purgonorgo. The first boss waits for your first hit.
- **Two openers and two champions** are drawn at random from twelve bosses, then **Duke Malvorath** is always last. Sometimes a **rival squad** of four takes a champion's place.
- Between bosses, everyone is healed and you get 25 seconds. You pick one of three **blessings**, small boosts for the whole squad until the run ends.
- A full clear gets a **grade**, from S to C, for your time and how often somebody fell.
- Before each fight you're told **which boss is next and what it does**, and which of the blessings on offer help against it.
- There are **three difficulties**, see below.
- **Practice** lets you fight one boss of your choice, for no marks.
- If you get knocked out, you're offered one Raise per run. Every lost run makes the next one a little easier, until you clear one.

## Normal, Heroic, Mythic

| | Normal | Heroic | Mythic |
|---|---|---|---|
| Boss health / damage | as always | 1.3x / 1.2x (the Duke 1.2x / 1.1x) | openers 1.5x / 1.4x (less as a pair), champions 1.35x / 1.23x, the Duke 1.3x / 1.15x |
| Tricks | the boss's own | one more | two more, some at the same time |
| Marks for a full clear | 10 | 20 | 35 |
| Opens after | level 70 | a clear on Normal | a clear on Heroic |

Heroic is what used to be called Hard, and old clears count. On Heroic and Mythic every boss also does this:

- **It changes at half health**, each in its own way. Widowglass sheds her plates: much faster, but weapons hurt her more.
- **It turns on somebody who isn't your tank** for 7 seconds, hitting much softer. Heal them, or break it off with a stun or a hard hit.
- **It makes a last stand at 10% health** and gets stronger every 6 seconds.

On Mythic, **the two openers fight side by side**. Bring either one down first: the other gets faster. Together they skip the three things above.

## Tricks to watch for

| What it says | What to do |
|---|---|
| Stun it now! | A big hit is coming: stun the boss, or hit it hard |
| Stun or silence! | It's praying to heal itself |
| Use magic! / Use weapons! | It's guarded against the other one |
| Heal the tank! | It attacks in a flurry, then gets tired |
| Helpers coming! | Kill them, or hold out for 45 seconds |
| Berserk! | It hits harder and faster until it falls |
| Protect them! | Heroic and Mythic: it's after somebody who isn't your tank |
| Finish it! | Heroic and Mythic: its last stand |
| Stop the cure! / Stun the thief! | From a rival squad |

The full lines are in the chat. The urgent ones also show in your linkshell's color, for people who only watch that tab. Only players in the run see them. With [Mistglass](https://github.com/redhairss/mistglass) 0.16.2 or newer you get banners on the screen too.

## A squad for it (optional)

`!bossrush squad` sets your squad up with jobs and gambits made for these fights, including stunning wind-ups by themselves. There are three: **I tank** (for Paladins), and **safe** and **fast**, where a mate tanks.

Know what it changes before you say yes:

- Your first five mates get new jobs. Your chat shows their old jobs first, so you can put them back.
- **Those jobs are raised to your level for good**, and their support jobs to half of it.
- Auto-equip is turned on for your squad.
- A gambit set you chose by hand is kept. Your own file of rule sets is never touched.
- It's not available to hardcore or randomized characters.

You don't have to use it. Any squad can fight.

## Commands

| Command | |
|---|---|
| `!bossrush` | the menu |
| `!bossrush start` / `heroic` / `mythic` / `practice` | begin (`hard` still works, it's Heroic) |
| `!bossrush squad` | a squad for Boss Rush |
| `!bossrush marks` / `shop` / `armor` | your marks, relic weapons, relic armor |
| `!bossrush report` | your last run in a few lines, without names, to send as feedback |
| `!bossrush leave` | leave the island |
| `!bossrush settings` | how long relics take and how strong bosses are (not for co-op guests) |

## Relic Marks

A full clear pays 10 marks on Normal, 20 on Heroic and 35 on Mythic. An S grade pays one more, and a clear without any blessings two more (both more on Heroic and Mythic). A relic weapon takes about 35 clears on Normal. That can be changed to about 20 or 60 in `!bossrush settings`. You need the starting relic in your inventory: marks pay for the upgrades, including materials, coins and waiting time.

**Gearing many jobs?** Two settings make that shorter. Both are off as it comes:

- `payTimes = 2` doubles all marks.
- `firstJob = 60` pays 60 marks for your first full clear on each job, about a set of relic armor at the casual prices. `!bossrush marks` shows which jobs still have it.

To use them, open `server/modules/boss_rush/lua/boss_rush_settings.lua` in Notepad and put these lines right under the `{`, then press STOP and PLAY in the launcher:

```lua
    payTimes = 2,
    firstJob = 60,
```

If you're updating from 0.15.0, your settings file was kept, so the new lines aren't in it yet. Add them the same way.

## Install

Close the game first. Both ways use the launcher, so there are no files to copy by hand.

**Way 1: from GitHub (easiest)**

1. In the launcher, open **OPTIONS > Mods**.
2. Press **Add from GitHub...**
3. Type `redhairss/xi-boss-rush` and press OK. The launcher downloads it, installs it and turns it on.
4. Press **PLAY**.

**Way 2: with the zip**

1. Download the `boss-rush` zip from [Releases](https://github.com/redhairss/xi-boss-rush/releases/latest). Don't unzip it.
2. In the launcher, open **OPTIONS > Mods**, press **Add a mod...** and pick the zip.
3. When it asks "Turn it on now?", answer **No**.
4. Find Boss Rush in the list, press **Turn on**, and say yes to its install script.
5. Press **PLAY**.

If you answered Yes in step 3, the launcher says it's on but hasn't installed it yet. Press **Reapply** on Boss Rush to finish.

**To check it worked**, type `!bossrush` in a city. The menu should open.

**Updates:** press **Check for mod updates** on the same page.

It changes no database tables and no program files. Your own numbers go in `server/modules/boss_rush/lua/boss_rush_settings.lua`, which updates leave alone.

**To remove it**, turn it off on the Mods page. Your marks stay on your character, and weapons and armor you bought stay yours. If you used `!bossrush squad`, your mates keep their new jobs and go back to the server's own gambits.

Playing with any mod on takes the shield off hardcore characters. That's the launcher's own rule.

## Feedback

Please tell me how it went, good or bad, in the Discord post or under [Issues](https://github.com/redhairss/xi-boss-rush/issues). This helps the most:

1. **Your job and level**, your squad's jobs, and the difficulty.
2. **What `!bossrush report` says** after the run.
3. **Which boss felt too easy, too hard or unfair**, and why.
4. Anything odd: a boss stuck in the ground, a win that didn't count, a message that made no sense.

I'd love to hear from people who **don't** play a tank, from co-op groups, and from anyone below level 75. Those are the least tested.

## Known limits

- One run at a time on a server.
- Several bosses have only been fought a few times.
- Winning a rival squad on Heroic or Mythic hasn't been tested live yet.
- Mythic's numbers are still being tuned: nobody has cleared it yet, and the softer champions and Duke of 0.18.2 haven't been fought live.

## Credits

Idea and testing by Redhairss. Made with help from Claude. Free and open source, GPL-3.0. Runs on XI: Forever Offline and LandSandBoat.
