# Notes For AI Agents

This project is a The Binding of Isaac: Repentance mod that exposes a global
`StatsAPI` table for other mods. Be conservative: keep public API compatibility,
prefer existing patterns, and avoid broad rewrites unless the user explicitly
asks for them.

## Project Shape

- Entry point: `main.lua`
- Core bootstrap/settings/save logic: `scripts/statsapi_core.lua`
- Main stats API, queueing, display, and callback wiring: `scripts/lib/stats.lua`
- Per-stat apply modules: `scripts/lib/stats/*.lua`
- Vanilla multiplier helpers: `scripts/lib/vanilla_multipliers.lua`
- Damage source helper: `scripts/lib/damage_utils.lua`
- Regression tests: `tests/` (fake game API, not read by the game)
- User docs: `README.en.md`, `README.ko.md`

## Worktree Rules

- Do not touch `metadata.xml` unless the user asks. Steam/Isaac tooling may
  modify it independently.
- The worktree may already contain user changes. Read before editing and never
  revert unrelated changes.
- Use `apply_patch` for manual edits.
- Prefer `rg` for searching.

## Stats Rules

- `Tears` and `FixedTears` are different concepts.
- `Tears` means regular fire-rate changes using shots-per-second math.
- `FixedTears` means direct `player.MaxFireDelay` changes. Negative additions
  make the player fire faster.
- Aliases `FireDelay`, `TearDelay`, and `FixedFireDelay` normalize to
  `FixedTears`.
- `CACHE_FIREDELAY` must evaluate both `Tears` and `FixedTears`; do not collapse
  them into one stat.
- `Speed` is clamped through `shared.ClampMoveSpeed`.
- Default speed cap is `2.0`, but callers can override it with:
  - `StatsAPI.stats.setSpeedCap(maxSpeed)`
  - `StatsAPI.stats.getSpeedCap()`
  - `StatsAPI.stats.resetSpeedCap()`
  - `StatsAPI.stats.speed.setCap/getCap/resetCap`
- Keep the old speed functions working when changing cap behavior.

## Damage And Poison

- Damage changes should keep tear poison damage in sync when the Isaac API
  exposes `player:GetTearPoisonDamage` and `player:SetTearPoisonDamage`.
- Unified damage uses `(base + add) * mult`.
- Player-slot damage is applied on top of unified damage as
  `current * playerMult + playerAdd`.
- Poison damage should follow the same final formula as damage for the relevant
  layer.
- Always read the current `player:GetTearPoisonDamage()` value. The game
  recomputes it on every `CACHE_DAMAGE` evaluation, just like `player.Damage`.
  Never cache a poison "base" value: that pins poison and blue fly damage to the
  first value seen and hides every later damage change.
- Do not call `SetTearPoisonDamage` when there is nothing to apply (`1.0x`, `+0`).

## Vanilla Multipliers

- `scripts/lib/vanilla_multipliers.lua` values follow EID item data
  (`descriptions/ab+`, `rep`, `rep+`/`rgon` `item_data.lua`, loaded in that order;
  each later file replaces whole entries). Re-check against EID when updating values.
- Game version detection mirrors EID: `REPENTANCE_PLUS` or `FontRenderSettings`
  (Rep+ builds before v1.9.7.7 have no `REPENTANCE_PLUS`).
- A multiplier value is a number, `function(player)`, or `{ rep = v, ["rep+"] = v }`.
  Rep+ falls back to `rep`. Keep the public table names and this value shape.
- The HUD calls `GetPlayerMultiplierSources` and the `GetPlayer*Multiplier` totals every
  render frame; keep them cheap (aura detection is cached per game frame). Totals must stay
  the product of `GetPlayerMultiplierSources`.
- HUD "last" multiplier is a stack: vanilla sources live in
  `multiplierDisplay.playerData[id].vanillaStack[stat]` and record the unified
  `sequenceCounter` at push time; `GetLiveDisplayCurrent` shows whichever of the vanilla
  top and the newest custom entry is newer. Removed sources pop back to the previous one.
- D8 is REPENTOGON-only (`GetD8*Modifier`); `GetD8FireDelayModifier` multiplies fire rate.
- A stat row is shown only while it has a multiplier (custom multiplier/additive multiplier
  with a sequence, or a vanilla source). `RecalculateStatMultiplier` passes
  `hasMultiplier` to `UpdateFromUnifiedSystem`, which drops the row when it is `false`.

## Persistence

- `unifiedMultipliers` is saved/restored through StatsAPI save data.
- The cache queue itself is runtime state and should not be treated as durable.
- `playerMultipliers` is runtime slot state. If another mod needs it after a
  game restart, that mod should re-register its player-slot effects.
- Run boundary: `StatsAPI._runPhase` goes `"ended"` (`MC_PRE_GAME_EXIT`) -> `"starting"`
  (first `MC_POST_PLAYER_INIT`, where the last run's tables are cleared) -> `"active"`
  (`MC_POST_GAME_STARTED`). Do not clear tables in `MC_POST_GAME_STARTED`: starting items
  have registered by then. The same seed gives the same `InitSeed`, so tables that are not
  cleared come back in the next run.
- Save every table in `unifiedMultipliers`, not just the listed players: a hidden Tainted
  Lazarus form is not in the player list.
- json cannot read back inf or nan. Check numbers with `StatsAPI.IsFinite` when they come in.

## Cache Queue

- One `MC_POST_UPDATE` callback flushes both systems. Mods register in `MC_EVALUATE_CACHE`,
  so every flush queues their stats again. Only stats whose totals differ from what was
  applied stay queued. Keeping all of them would evaluate forever; dropping all of them
  loses changes made during an evaluation.
- `CACHE_ALL` contains the other flags. Never add it to them.
- If changing persistence, update both code and README examples/notes.

## Documentation

- Keep `README.en.md` and `README.ko.md` in sync when changing public behavior.
- README examples are intended to be copyable Lua snippets.
- Document behavior differences, not just function names. In particular, avoid
  describing all stats with one formula because `Tears` and `FixedTears` are
  special.

## Verification

- Run `python tests/test_statsapi.py` (needs `lupa` and the installed game). Add a case to
  `tests/cases.lua` for every bug you fix. Pass an older copy of the mod as an argument to
  see that the new case fails there.
- Parse changed Lua files with `luaparse` when possible.
- Do not rely on a full-tree `luaparse` pass as a clean signal: the existing
  `scripts/lib/damage_utils.lua` uses Lua bitwise syntax such as `flag & ...`,
  which the current `luaparse` command reports as an error.
- For README Lua blocks, parsing snippets through temporary `.lua` files is more
  reliable than passing code through shell arguments.
- In-game behavior still needs Isaac runtime testing; local parsing only catches
  syntax/load-shape issues.

## Loader Notes

- Isaac mods may differ in whether `include` or `require` succeeds for a path.
- Existing loaders try dot and slash path variants. Preserve that compatibility
  when moving files.
- Per-stat modules should tolerate shared helpers being absent where practical,
  but the normal load order is `shared.lua` first, then stat modules.

