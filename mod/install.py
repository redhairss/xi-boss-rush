"""Puts Boss Rush in the server's modules/boss_rush folder. No database, no program files. Your settings file is kept on updates."""
import os

FILES = "files/boss_rush/lua"


def install(ctx):
    old = os.path.join(ctx.server_dir, "modules", "custom", "late", "boss_rush.lua")
    if os.path.exists(old):
        raise RuntimeError("Boss Rush is already here, put in by hand: take modules/custom/late/boss_rush.lua away first. Two of them at once don't work.")
    target = os.path.join(ctx.server_dir, "modules", "boss_rush", "lua")
    for name in ("boss_rush.lua", "boss_rush_squads.lua"):
        ctx.install_file(FILES + "/" + name, os.path.join(target, name))
    settings = os.path.join(target, "boss_rush_settings.lua")
    if os.path.exists(settings):
        ctx.log("Your boss_rush_settings.lua was kept.")
    else:
        ctx.install_file(FILES + "/boss_rush_settings.lua", settings)
