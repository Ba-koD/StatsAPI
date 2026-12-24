# StatsAPI Documentation (EN)

[한국어 버전](README.ko.md)

This section documents only integration and runtime behavior (no install/introduction details).

<a id="en-1-registration"></a>
### 1) Registration (Integration)

#### 1-1. Basic Rule

- `StatsAPI` is a global table, so you can use it without `require`.
- Always guard with an existence check in your mod.

```lua
if not StatsAPI then return end
```

#### 1-2. Multiplier Registration Example

`SetItemMultiplier` overwrites the value for the same `itemID + statType`, so calling it repeatedly in `MC_EVALUATE_CACHE` is safe.

```lua
local mod = RegisterMod("My Mod", 1)
local ITEM_ID = Isaac.GetItemIdByName("My Item")
local ITEM_KEY = "my_mod:my_item"

mod:AddCallback(ModCallbacks.MC_EVALUATE_CACHE, function(_, player, cacheFlag)
    if not StatsAPI then return end

    if cacheFlag == CacheFlag.CACHE_DAMAGE then
        if player:HasCollectible(ITEM_ID) then
            local count = player:GetCollectibleNum(ITEM_ID)
            StatsAPI.stats.unifiedMultipliers:SetItemMultiplier(
                player,
                ITEM_KEY,
                "Damage",
                1.2 ^ count,
                "My Item"
            )
        else
            StatsAPI.stats.unifiedMultipliers:RemoveItemMultiplier(player, ITEM_KEY, "Damage")
        end
    end
end)
```

#### 1-3. Addition / Additive Multiplier Example

`SetItemAddition` and `SetItemAdditiveMultiplier` are cumulative.
If called every frame with the same value, they keep accumulating.

Use an event/edge pattern (apply only when state changes):

```lua
local mod = RegisterMod("My Mod", 1)
local ITEM_ID = Isaac.GetItemIdByName("My Item")
local ITEM_KEY = "my_mod:my_item"
local lastCount = {}

mod:AddCallback(ModCallbacks.MC_POST_PEFFECT_UPDATE, function(_, player)
    if not StatsAPI then return end

    local ptr = GetPtrHash(player)
    local now = player:GetCollectibleNum(ITEM_ID)
    local prev = lastCount[ptr] or 0

    if now > prev then
        for _ = 1, (now - prev) do
            StatsAPI.stats.unifiedMultipliers:SetItemAddition(player, ITEM_KEY, "Tears", 0.3, "My Item")
        end
    elseif now < prev then
        -- RemoveItemAddition clears both Addition and AdditiveMultiplier
        StatsAPI.stats.unifiedMultipliers:RemoveItemAddition(player, ITEM_KEY, "Tears")
    end

    lastCount[ptr] = now
end)
```

#### 1-4. Temporary Disable Example (Multiplier)

`SetItemMultiplierDisabled` toggles a multiplier entry without deleting it.

```lua
local um = StatsAPI.stats.unifiedMultipliers

-- Multiplier must exist first
um:SetItemMultiplier(player, ITEM_KEY, "Damage", 1.5, "My Item")

-- Temporary disable (keeps stored value, stops applying it)
um:SetItemMultiplierDisabled(player, ITEM_KEY, "Damage", true)

-- Re-enable
um:SetItemMultiplierDisabled(player, ITEM_KEY, "Damage", false)
```

<a id="en-2-api"></a>
### 2) API

#### 2-1. Register APIs

- `SetItemMultiplier(player, itemID, statType, multiplier, description)`
  - Register/update multiplicative value (overwrite)
- `MultiplyItemMultiplier(player, itemID, statType, factor, description)`
  - Multiply and accumulate on the existing multiplier (`1.0 * factor` if missing)
- `SetItemAddition(player, itemID, statType, addition, description)`
  - Register additive value (cumulative)
- `SetItemAdditiveMultiplier(player, itemID, statType, multiplierValue, description)`
  - Register additive multiplier (internally accumulates `multiplierValue - 1`)

#### 2-2. Remove/Disable APIs

- `RemoveItemMultiplier(player, itemID, statType)`
  - Removes the multiplier, addition and additive multiplier of that `itemID + statType`
- `SetItemMultiplierDisabled(player, itemID, statType, disabled)`
  - Disables/enables an existing multiplier entry without deleting it
  - `true` = disable, `false` = enable
  - Return value: success flag (`boolean`)
- `RemoveItemAddition(player, itemID, statType)`
  - Removes both addition and additive multiplier

#### 2-3. Query APIs

- `GetMultipliers(player, statType)`
  - Returns `current, total`
- `GetAllMultipliers(player)`
  - Returns all tracked stat data for the player

#### 2-4. Valid `statType` Strings

- `"Damage"`
- `"Tears"`
- `"Speed"`
- `"Range"`
- `"Luck"`
- `"ShotSpeed"`
- `"FixedTears"` (aliases: `"FireDelay"`, `"TearDelay"`, `"FixedFireDelay"`)

Speed cap APIs:

- Default maximum speed is `2.0`.
- `StatsAPI.stats.setSpeedCap(maxSpeed)` changes the cap used by all Speed applications.
- `StatsAPI.stats.getSpeedCap()` returns the current cap.
- `StatsAPI.stats.resetSpeedCap()` restores the default `2.0` cap.
- `StatsAPI.stats.speed.setCap/getCap/resetCap` are aliases for the same cap.

#### 2-5. Damage/Poison Synchronization

- If both `player:GetTearPoisonDamage` and `player:SetTearPoisonDamage` exist
  (the setter is REPENTOGON-only), every damage change made through StatsAPI is
  applied to tear poison damage as well. The game uses that value for poison/burn
  ticks and damage-scaled effects such as blue flies.
- Poison damage is always derived from the value the game computed in the current
  `CACHE_DAMAGE` evaluation, so vanilla damage ups/downs keep flowing into it.
  When StatsAPI has nothing to apply (`1.0x`, `+0`), poison damage is left untouched.
- Unified damage formula: `(base + add) * multiplier` (poison: `(poison + add) * multiplier`)
- Player-slot damage formula: `current * multiplier + add` (poison uses the same formula)
- `StatsAPI.stats.damage.applyMultiplier/applyAddition` and their `Scaled` variants
  apply the same operation to poison damage. If `minDamage` clamps the damage,
  poison follows the change that was actually applied to damage.

---

<a id="en-2-6-player-multipliers"></a>
#### 2-6. Player-Slot API (`playerMultipliers`)

`StatsAPI.stats.unifiedMultipliers` stores data keyed by **character entity** (`player.InitSeed`).  
`StatsAPI.stats.playerMultipliers` stores data keyed by **player slot number** (`StatsAPI:GetPlayerSlot(player)`).  
`GetPlayerSlot` returns the `i` of `Isaac.GetPlayer(i)`. Another body that is not in the player list (The Soul, and with REPENTOGON the hidden Tainted Lazarus form) has the number of its owner. It returns `nil` when the player is not found.

**Key difference:** The slot key remains constant even when the underlying `EntityPlayer` object changes (e.g. Tainted Lazarus flip), so slot data persists across character transformations.

**Persistence note:** `unifiedMultipliers` is saved/restored through StatsAPI save data. `playerMultipliers` is runtime slot state that is never written to a file. It is still there when you go to the menu and continue the same run without closing the game, but after a game restart your mod has to register it again.

**Co-op use case:** Track effects per human player slot (slot 0 = Player 1, slot 1 = Player 2) independently of which character each player is using.

**Application order:** `unifiedMultipliers` is applied first, then `playerMultipliers` is stacked on top (multiplicative).  
For `Damage`, `Speed`, `Range`, `Luck`, and `ShotSpeed`: `(base + add_u) * mult_u * mult_p + add_p`  
For `Tears`: base shots-per-second is multiplied first, then SPS additions are applied.  
For `FixedTears`: values are applied directly to `MaxFireDelay` after regular `Tears`; negative additions increase fire rate.

##### Register APIs

- `playerMultipliers:SetMultiplier(player, sourceKey, statType, multiplier, description)`
  - Register/overwrite multiplier. Safe to call repeatedly in `MC_EVALUATE_CACHE`.
- `playerMultipliers:MultiplyMultiplier(player, sourceKey, statType, factor, description)`
  - Multiply and accumulate on the existing multiplier (`1.0 * factor` if missing)
- `playerMultipliers:SetAddition(player, sourceKey, statType, addition, description)`
  - Cumulative addition. Re-calling with the same `sourceKey+statType` keeps accumulating.
- `playerMultipliers:SetAdditiveMultiplier(player, sourceKey, statType, multiplierValue, description)`
  - Cumulative additive multiplier. Internally accumulates `multiplierValue - 1`.

##### Remove/Disable APIs

- `playerMultipliers:SetMultiplierDisabled(player, sourceKey, statType, disabled)`
  - Disable (`true`) / re-enable (`false`) without deleting. Returns: changed flag (`boolean`)
- `playerMultipliers:RemoveMultiplier(player, sourceKey, statType)`
  - Removes multiplier + addition + additive multiplier all together
- `playerMultipliers:RemoveAddition(player, sourceKey, statType)`
  - Removes addition + additive multiplier only (base multiplier is kept)

##### Query APIs

- `playerMultipliers:GetMultipliers(player, statType)`
  - Returns `totalMultiplier, totalAdditions`. Defaults to `1.0, 0.0` when no data.
- `playerMultipliers:GetAllMultipliers(player)`
  - Returns the `statTotals` table for the player's slot
- `playerMultipliers:ResetPlayer(player)`
  - Clears all data for the player's slot

##### Example: Registering a multiplier in MC_EVALUATE_CACHE

```lua
local mod = RegisterMod("My Mod", 1)
local ITEM_ID = Isaac.GetItemIdByName("My Item")
local ITEM_KEY = "my_mod:my_item:slot"

mod:AddCallback(ModCallbacks.MC_EVALUATE_CACHE, function(_, player, cacheFlag)
    if not StatsAPI then return end
    local pm = StatsAPI.stats.playerMultipliers

    if cacheFlag == CacheFlag.CACHE_DAMAGE then
        if player:HasCollectible(ITEM_ID) then
            local count = player:GetCollectibleNum(ITEM_ID)
            -- Stored per player SLOT — persists even if the character entity changes
            pm:SetMultiplier(player, ITEM_KEY, "Damage", 1.2 ^ count, "My Item")
        else
            pm:RemoveMultiplier(player, ITEM_KEY, "Damage")
        end
    end
end)
```

##### Example: Cumulative addition (call only on state change)

```lua
local mod = RegisterMod("My Mod", 1)
local ITEM_ID = Isaac.GetItemIdByName("My Item")
local ITEM_KEY = "my_mod:my_item:slot"
local lastCount = {}

mod:AddCallback(ModCallbacks.MC_POST_PEFFECT_UPDATE, function(_, player)
    if not StatsAPI then return end
    local pm = StatsAPI.stats.playerMultipliers

    local slot = StatsAPI:GetPlayerSlot(player)
    if not slot then return end
    local now  = player:GetCollectibleNum(ITEM_ID)
    local prev = lastCount[slot] or 0

    if now > prev then
        for _ = 1, (now - prev) do
            pm:SetAddition(player, ITEM_KEY, "Tears", 0.3, "My Item")
        end
    elseif now < prev then
        pm:RemoveAddition(player, ITEM_KEY, "Tears")
    end
    lastCount[slot] = now
end)
```

---

<a id="en-2-7-vanilla-multipliers"></a>
#### 2-7. Vanilla Multipliers (Rep / Rep+)

`StatsAPI.VanillaMultipliers` holds the vanilla damage and fire rate multipliers used by the HUD
(vanilla display tracking) and by the `Scaled` helpers (`applyMultiplierScaled`, `applyAdditionScaled`).

- Values follow EID (External Item Descriptions) item data. EID stores Rep values and lets Rep+
  override only what changed; StatsAPI uses the same layering.
- The game version is detected the same way EID does: `REPENTANCE_PLUS`, or the Rep+-only
  `FontRenderSettings` class for Rep+ builds older than v1.9.7.7.
- Currently the only vanilla multiplier that differs between versions is the Star of Bethlehem
  aura damage (Rep `x1.8`, Rep+ `x1.2`).
- Hallowed auras (Hallowed Ground poop, Holy Poop, holy Dip, Star of Bethlehem) are detected with
  `player:GetHallowedGroundCountdown()` on REPENTOGON, and with position checks otherwise.
- D8 multipliers (damage, fire rate, range, speed) are read from REPENTOGON's
  `player:GetD8*Modifier()` getters; without REPENTOGON they are not tracked.
- Not tracked: per-eye multipliers (The Peeper, The Scooper, Stye, Eye Drops), the Succubus aura,
  and Cracked Crown.

HUD "last" multiplier works like a stack. Each vanilla source (character, item, effect, aura, D8)
and each custom multiplier is pushed when it appears. When a source disappears (for example
20/20 removing the Mutant Spider fire rate penalty), it is removed from the stack and the one
below it is shown as "last" again. A source whose value changes (D8 reroll) moves to the top.
The final multiplier always shows the current product. When no multiplier is left for a stat
(nothing, or only flat additions), its row is hidden instead of showing `x1.00/x1.00`.
Multipliers are shown with two decimals, or three when two would round a real change to
`1.00` (for example D8 `x0.997`).

| Function | Description |
|---|---|
| `VanillaMultipliers:GetGameVersion()` | `"rep"` or `"rep+"` |
| `VanillaMultipliers:IsRepentancePlus()` | `true` on Rep+ |
| `VanillaMultipliers:GetPlayerDamageMultiplier(player)` | Character x items x aura x D8 damage multiplier |
| `VanillaMultipliers:GetPlayerFireRateMultiplier(player)` | Character x items x effects x aura x D8 fire rate multiplier |
| `VanillaMultipliers:GetPlayerRangeMultiplier(player)` | Vanilla range multiplier (currently D8 only) |
| `VanillaMultipliers:GetPlayerSpeedMultiplier(player)` | Vanilla speed multiplier (currently D8 only) |
| `VanillaMultipliers:GetPlayerMultiplierSources(player, statType)` | Sources behind the totals as `{ key, value }` (`"Damage"`, `"Tears"`, `"Range"`, `"Speed"`) |
| `VanillaMultipliers:GetItemDamageMultiplier(player, itemID)` | Damage multiplier of one item |
| `VanillaMultipliers:GetItemFireRateMultiplier(player, itemID)` | Fire rate multiplier of one item |
| `VanillaMultipliers:ResolveMultiplier(value, player)` | Resolves a number, function or per-version value |

Tables: `CollectibleDamage`, `CharacterDamage`, `CollectibleFireRate`, `CharacterFireRate`,
`NullEffectFireRate`, `AuraDamage`, `AuraFireRate`.
Each value is a number, a `function(player)` returning a number (return `1` for "no effect"),
or a per-version table. When `["rep+"]` is omitted, Rep+ uses the `rep` value.

```lua
local VM = StatsAPI.VanillaMultipliers

-- Same multiplier on both versions
VM.CollectibleDamage[CollectibleType.COLLECTIBLE_SACRED_HEART] = 2.3

-- Different multiplier per version
VM.AuraDamage.starOfBethlehem = { rep = 1.8, ["rep+"] = 1.2 }

-- Per-version value with a condition (Rep+ falls back to the rep function)
VM.CollectibleFireRate[CollectibleType.COLLECTIBLE_SOY_MILK] = {
    rep = function(player)
        if player:HasCollectible(CollectibleType.COLLECTIBLE_ALMOND_MILK) then return 1 end
        return 5.5
    end,
}

local player = Isaac.GetPlayer(0)
print(VM:GetGameVersion(), VM:GetPlayerDamageMultiplier(player), VM:GetPlayerFireRateMultiplier(player))
```

<a id="en-3-runtime-flow"></a>
### 3) Runtime Flow

#### 3-1. Initialization

1. `main.lua` loads `scripts/statsapi_core.lua`
2. `statsapi_core.lua` creates global `StatsAPI`
3. Loads `scripts/lib/stats.lua`, `scripts/lib/stats/*.lua`, `scripts/lib/vanilla_multipliers.lua`, `scripts/lib/damage_utils.lua`
4. Registers HUD render callback

#### 3-2. Apply Flow After Registration

1. External mod calls a `SetItem*` API
2. Internal player data is updated and `RecalculateStatMultiplier` runs
3. Target cache flag is queued in `pendingCache`
4. `MC_POST_UPDATE` flushes the queues of both systems together with `AddCacheFlags` + `EvaluateItems`
5. `MC_EVALUATE_CACHE` applies final values to actual player stats
6. Of the values registered during that evaluation, only stats whose totals really changed are evaluated again on the next update

#### 3-3. Save/Load Flow

- `MC_PRE_GAME_EXIT` and every new floor (`MC_POST_NEW_LEVEL`): saves per-player multiplier state, including hidden forms that are not in the player list
- First `MC_POST_PLAYER_INIT` after a run ended: clears the data of that run
  - Values registered from here until `MC_POST_GAME_STARTED` (starting items, for example) stay in the new run.
- `MC_POST_GAME_STARTED`: reads the settings of the current save slot again, then
  - New run: drops the saved data of the last run
  - Continue run: loads saved data (it replaces unified values registered before this point)
  - Re-evaluates the whole cache

<a id="en-4-files"></a>
### 4) File Roles

- `main.lua`
  - Core loader only (`require("scripts/statsapi_core")`)

- `scripts/statsapi_core.lua`
  - Creates global `StatsAPI`
  - Logging/debug/save system
  - Sub-module loading
  - Save callbacks for game exit and new floors

- `scripts/lib/stats.lua`
  - Core logic
  - Unified multiplier data model
  - `SetItem*`, `Remove*`, `Get*` APIs
  - Cache queue/apply (`MC_POST_UPDATE`, `MC_EVALUATE_CACHE`)
  - HUD rendering

- `scripts/lib/stats/*.lua`
  - Per-stat apply modules (`damage`, `tears`, `fixed_tears`, `speed`, `range`, `luck`, `shot_speed`)
  - Shared stat helpers (`shared.lua`)

- `scripts/lib/vanilla_multipliers.lua`
  - Vanilla character/item/aura damage and fire rate multiplier tables (EID-based, Rep/Rep+)
  - Scaling utility functions

- `scripts/lib/damage_utils.lua`
  - Provides `isSelfInflictedDamage(flags, source)`
  - Self-damage detection helper from flag/source context

- `tests/`
  - Regression tests that run the mod's real files on a fake game API: `python tests/test_statsapi.py` (needs `lupa`)
  - The game does not read this folder.

- `watch.sh`
  - Development tool that sends `luamod` when a file changes. It only works while debug mode is on
    in the game (console command `statutils_debug`, or Mod Config Menu).

<a id="en-5-notes"></a>
### 5) Common Pitfalls

- `SetItemAddition` and `SetItemAdditiveMultiplier` are cumulative.
- `SetItemMultiplierDisabled` only applies to multiplier entries (`SetItemMultiplier`).
- Disabled state is persisted through save/load.
- If Mod Config Menu is installed, you can toggle HUD rendering at `StatsAPI > Display > Multiplier HUD`, and choose `Last Multiplier / Final Multiplier / Both` at `HUD Display Mode`.
- You can configure `Hold To Show`, `Fade In`, and `Fade Out` independently (in seconds) at `StatsAPI > Timing`.
- HUD position follows Isaac's `Options.HUDOffset`, and can be fine-tuned with `StatsAPI > Display > HUD Offset X/Y`.
- Numbers must be finite. Infinity and NaN are not registered and log an error.
- `RemoveItemAddition` removes additive multiplier data as well.
- `statType` typos/case mismatch will not apply.
- Always check `if not StatsAPI then return end` before calling API.
