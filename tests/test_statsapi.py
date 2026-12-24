"""Runs tests/cases.lua on the mod's real files with a fake game, once as the plain game
and once with the functions REPENTOGON adds.

    python tests/test_statsapi.py [mod folder]

Needs lupa and the installed game (its enums.lua and json.lua). Give another folder to run
the same cases on an older copy of the mod.
"""
from pathlib import Path
import sys

from lupa.lua53 import LuaRuntime

HERE = Path(__file__).resolve().parent
MOD = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else HERE.parent
GAME = HERE.parents[2]


def cases(rgon):
    lua = LuaRuntime(encoding='latin-1')
    text = lambda path: path.read_bytes().decode('latin-1').replace('\r\n', '\n')
    run = lua.eval('function(code, name, ...) return assert(load(code, "@" .. name))(...) end')
    lua.globals().FAKE_ISAAC = lua.table(game=GAME.as_posix() + '/', mod=MOD.as_posix() + '/', rgon=rgon)
    files = lua.table(metadata=text(MOD / 'metadata.xml'),
                      readme=lua.table_from({name: text(MOD / name) for name in ('README.ko.md', 'README.en.md')}))
    return run(text(HERE / 'cases.lua'), 'cases.lua', run(text(HERE / 'fake_isaac.lua'), 'fake_isaac.lua'), files)


if __name__ == '__main__':
    failed = 0
    for rgon in (False, True):
        result = cases(rgon)
        failed += result.count('FAIL ')
        print('== with REPENTOGON ==' if rgon else '== plain game ==')
        print(result.encode('latin-1').decode('utf-8', 'replace'))
    print(f'{failed} failed')
    sys.exit(1 if failed else 0)
