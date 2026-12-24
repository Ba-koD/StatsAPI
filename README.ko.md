# StatsAPI 문서 (KO)

[English version](README.en.md)

이 문서는 설치/소개를 빼고, **다른 모드에서 어떻게 등록하고 어떻게 동작하는지**만 정리합니다.

<a id="kr-1-registration"></a>
### 1) 등록 방법 (연동 코드)

#### 1-1. 기본 규칙

- `StatsAPI`는 전역 테이블이라 `require` 없이 바로 사용합니다.
- 다른 모드에서는 항상 먼저 존재 여부를 체크합니다.

```lua
if not StatsAPI then return end
```

#### 1-2. 배율(Multiplier) 등록 예시

`SetItemMultiplier`는 같은 `itemID + statType`를 다시 호출하면 **덮어쓰기**라서, `MC_EVALUATE_CACHE`에서 반복 호출해도 안전합니다.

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

#### 1-3. 덧셈(Addition) / 가산 배율(Additive Multiplier) 등록 예시

`SetItemAddition`, `SetItemAdditiveMultiplier`는 **누적형**입니다.
같은 값을 프레임마다 계속 호출하면 값이 계속 더해집니다.

그래서 아래처럼 "변화가 생긴 순간"에만 호출하는 패턴을 권장합니다.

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
        -- RemoveItemAddition은 Addition + AdditiveMultiplier를 같이 제거함
        StatsAPI.stats.unifiedMultipliers:RemoveItemAddition(player, ITEM_KEY, "Tears")
    end

    lastCount[ptr] = now
end)
```

#### 1-4. 배율 임시 비활성화(Disable) 예시

`SetItemMultiplierDisabled`는 multiplier 엔트리를 삭제하지 않고 ON/OFF 합니다.

```lua
local um = StatsAPI.stats.unifiedMultipliers

-- 먼저 multiplier가 등록되어 있어야 함
um:SetItemMultiplier(player, ITEM_KEY, "Damage", 1.5, "My Item")

-- 임시 비활성화 (값은 저장된 채 적용만 중지)
um:SetItemMultiplierDisabled(player, ITEM_KEY, "Damage", true)

-- 다시 활성화
um:SetItemMultiplierDisabled(player, ITEM_KEY, "Damage", false)
```

<a id="kr-2-api"></a>
### 2) API 설명

#### 2-1. 등록 API

- `SetItemMultiplier(player, itemID, statType, multiplier, description)`
  - 곱셈 배율 등록/갱신 (덮어쓰기)
- `MultiplyItemMultiplier(player, itemID, statType, factor, description)`
  - 기존 배율에 `factor`를 곱해 누적 (없으면 `1.0 * factor`)
- `SetItemAddition(player, itemID, statType, addition, description)`
  - 덧셈 등록 (누적)
- `SetItemAdditiveMultiplier(player, itemID, statType, multiplierValue, description)`
  - 가산 배율 등록 (내부적으로 `multiplierValue - 1` 누적)

#### 2-2. 해제/비활성화 API

- `RemoveItemMultiplier(player, itemID, statType)`
  - 해당 `itemID + statType`의 multiplier + addition + additive multiplier를 모두 제거
- `SetItemMultiplierDisabled(player, itemID, statType, disabled)`
  - multiplier 엔트리를 삭제하지 않고 비활성화/재활성화
  - `true` = disable, `false` = enable
  - 반환값: 적용 여부(`boolean`)
- `RemoveItemAddition(player, itemID, statType)`
  - addition + additive multiplier를 함께 제거

#### 2-3. 조회 API

- `GetMultipliers(player, statType)`
  - `current, total` 반환
- `GetAllMultipliers(player)`
  - 플레이어의 전체 스탯 데이터 반환

#### 2-4. statType 문자열

아래 문자열만 사용합니다 (대소문자 포함):

- `"Damage"`
- `"Tears"`
- `"Speed"`
- `"Range"`
- `"Luck"`
- `"ShotSpeed"`
- `"FixedTears"` (aliases: `"FireDelay"`, `"TearDelay"`, `"FixedFireDelay"`)

Speed 상한 API:

- 기본 최대 speed는 `2.0`입니다.
- `StatsAPI.stats.setSpeedCap(maxSpeed)`로 모든 Speed 적용에서 쓰는 상한을 바꿉니다.
- `StatsAPI.stats.getSpeedCap()`은 현재 상한을 반환합니다.
- `StatsAPI.stats.resetSpeedCap()`은 기본값 `2.0`으로 되돌립니다.
- `StatsAPI.stats.speed.setCap/getCap/resetCap`도 같은 상한을 쓰는 별칭입니다.

#### 2-5. 데미지/Poison 동기화

- `player:GetTearPoisonDamage`와 `player:SetTearPoisonDamage`가 모두 존재하면
  (setter는 REPENTOGON 전용), StatsAPI로 적용하는 모든 데미지 변경이 Poison 데미지에도
  같이 반영됩니다. 게임은 이 값을 독/화상 틱과 파란 파리 같은 데미지 비례 효과에 사용합니다.
- Poison 데미지는 항상 현재 `CACHE_DAMAGE` 평가에서 게임이 계산한 값을 기준으로 적용되므로,
  바닐라 데미지 증감도 그대로 따라갑니다. StatsAPI가 적용할 값이 없으면(`1.0x`, `+0`)
  Poison 데미지는 건드리지 않습니다.
- Unified Damage 적용식: `(base + add) * multiplier` (Poison: `(poison + add) * multiplier`)
- 플레이어 슬롯 Damage 적용식: `current * multiplier + add` (Poison도 같은 수식)
- `StatsAPI.stats.damage.applyMultiplier/applyAddition`과 `Scaled` 변형도 같은 연산을
  Poison 데미지에 적용합니다. `minDamage`로 데미지가 보정되면 Poison은 실제로 데미지에
  적용된 변화량을 따라갑니다.

---

<a id="kr-2-6-player-multipliers"></a>
#### 2-6. 플레이어 슬롯 API (`playerMultipliers`)

`StatsAPI.stats.unifiedMultipliers`는 **캐릭터 엔터티(`player.InitSeed`)** 기준으로 데이터를 저장합니다.  
`StatsAPI.stats.playerMultipliers`는 **플레이어 슬롯 번호(`StatsAPI:GetPlayerSlot(player)`)** 기준으로 저장합니다.  
`GetPlayerSlot`은 `Isaac.GetPlayer(i)`의 `i`를 돌려줍니다. 목록에 없는 다른 몸(The Soul, REPENTOGON에서는 숨은 Tainted Lazarus 폼)은 주인과 같은 번호이고, 찾지 못하면 `nil`입니다.

**차이점:** 같은 슬롯이면 캐릭터 변신 후에도 데이터가 유지됩니다.  
예: Tainted Lazarus 플립 — 두 폼이 슬롯 0을 공유하므로 같은 배율 데이터를 봅니다.

**저장 범위:** `unifiedMultipliers`는 StatsAPI 저장 데이터로 복원됩니다. `playerMultipliers`는 파일에 저장하지 않는 런타임 슬롯 상태입니다. 게임을 끄지 않고 메뉴에 갔다가 같은 런을 이어하면 남아 있지만, 게임을 다시 켜면 외부 모드가 다시 등록해야 합니다.

**코옵에서의 활용:** 플레이어 1(슬롯 0)과 플레이어 2(슬롯 1)의 효과를 분리 관리할 때 유용합니다.

**적용 순서:** `unifiedMultipliers` 먼저 적용 → `playerMultipliers` 추가 적용 (곱셈 스택)  
`Damage`, `Speed`, `Range`, `Luck`, `ShotSpeed`: `(base + add_u) * mult_u * mult_p + add_p`  
`Tears`: 기본 SPS에 배율을 먼저 곱한 뒤 SPS 덧셈을 적용합니다.  
`FixedTears`: 일반 `Tears` 적용 뒤 `MaxFireDelay`에 직접 적용됩니다. 음수 덧셈은 연사 속도를 올립니다.

##### 등록 API

- `playerMultipliers:SetMultiplier(player, sourceKey, statType, multiplier, description)`
  - 배율 등록/덮어쓰기. `MC_EVALUATE_CACHE`에서 반복 호출해도 안전.
- `playerMultipliers:MultiplyMultiplier(player, sourceKey, statType, factor, description)`
  - 기존 배율에 `factor`를 곱해 누적 (없으면 `1.0 * factor`)
- `playerMultipliers:SetAddition(player, sourceKey, statType, addition, description)`
  - 덧셈 누적. 같은 `sourceKey+statType` 재호출 시 값이 더해짐.
- `playerMultipliers:SetAdditiveMultiplier(player, sourceKey, statType, multiplierValue, description)`
  - 가산 배율 누적. 내부적으로 `multiplierValue - 1` 씩 더함.

##### 해제/비활성화 API

- `playerMultipliers:SetMultiplierDisabled(player, sourceKey, statType, disabled)`
  - 엔트리 보존하며 비활성화(`true`) / 재활성화(`false`). 반환값: 변경 여부(`boolean`)
- `playerMultipliers:RemoveMultiplier(player, sourceKey, statType)`
  - multiplier + addition + additive multiplier 전부 제거
- `playerMultipliers:RemoveAddition(player, sourceKey, statType)`
  - addition + additive multiplier만 제거 (base multiplier 유지)

##### 조회 API

- `playerMultipliers:GetMultipliers(player, statType)`
  - `totalMultiplier, totalAdditions` 반환. 없으면 `1.0, 0.0`.
- `playerMultipliers:GetAllMultipliers(player)`
  - 슬롯의 전체 `statTotals` 테이블 반환
- `playerMultipliers:ResetPlayer(player)`
  - 해당 슬롯의 모든 데이터 초기화

##### 예시: MC_EVALUATE_CACHE에서 배율 등록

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
            -- 플레이어 슬롯 기준으로 저장 (캐릭터 변신 후에도 유지)
            pm:SetMultiplier(player, ITEM_KEY, "Damage", 1.2 ^ count, "My Item")
        else
            pm:RemoveMultiplier(player, ITEM_KEY, "Damage")
        end
    end
end)
```

##### 예시: 누적 덧셈 (상태 변화 시점에만 호출)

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

<a id="kr-2-7-vanilla-multipliers"></a>
#### 2-7. 바닐라 배수 (Rep / Rep+)

`StatsAPI.VanillaMultipliers`는 HUD의 바닐라 배수 표시와 `Scaled` 헬퍼
(`applyMultiplierScaled`, `applyAdditionScaled`)가 쓰는 바닐라 데미지/연사 배수를 가지고 있습니다.

- 값은 EID(External Item Descriptions) 아이템 데이터를 따릅니다. EID는 Rep 값을 기본으로 두고
  Rep+에서 바뀐 항목만 덮어쓰며, StatsAPI도 같은 방식을 씁니다.
- 게임 버전은 EID와 같은 방식으로 감지합니다: `REPENTANCE_PLUS`, 또는 v1.9.7.7 이전 Rep+ 빌드를 위해
  Rep+에만 있는 `FontRenderSettings` 클래스.
- 현재 버전별로 값이 다른 바닐라 배수는 Star of Bethlehem 오라 데미지뿐입니다 (Rep `x1.8`, Rep+ `x1.2`).
- 성스러운 오라(Hallowed Ground 똥, Holy Poop, 성스러운 딥, Star of Bethlehem)는 REPENTOGON에서는
  `player:GetHallowedGroundCountdown()`으로, 그 외에는 위치 거리로 감지합니다.
- D8 배수(데미지, 연사, 사거리, 이동 속도)는 REPENTOGON의 `player:GetD8*Modifier()`로 읽습니다.
  REPENTOGON이 없으면 추적하지 않습니다.
- 추적하지 않는 것: 한쪽 눈 전용 배수(The Peeper, The Scooper, Stye, Eye Drops), Succubus 오라, Cracked Crown.

HUD의 "마지막 배수"는 스택처럼 동작합니다. 바닐라 출처(캐릭터, 아이템, 효과, 오라, D8)와 커스텀 배수는
생길 때마다 스택 맨 위에 올라갑니다. 출처가 사라지면(예: 20/20이 Mutant Spider 연사 페널티를 없앰)
스택에서 빠지고 그 아래 배수가 다시 "마지막 배수"로 표시됩니다. 값이 바뀐 출처(D8 재굴림)는 맨 위로 올라갑니다.
종합 배수는 항상 현재 곱을 보여줍니다. 스탯에 남은 배수가 없으면(아무것도 없거나 덧셈만 있으면)
`x1.00/x1.00`을 보여주지 않고 줄을 숨깁니다.
배수는 소수 둘째 자리까지 표시하되, 1이 아닌 값이 `1.00`으로 반올림되면 셋째 자리까지 표시합니다
(예: D8 `x0.997`).

| 함수 | 설명 |
|---|---|
| `VanillaMultipliers:GetGameVersion()` | `"rep"` 또는 `"rep+"` |
| `VanillaMultipliers:IsRepentancePlus()` | Rep+면 `true` |
| `VanillaMultipliers:GetPlayerDamageMultiplier(player)` | 캐릭터 x 아이템 x 오라 x D8 데미지 배수 |
| `VanillaMultipliers:GetPlayerFireRateMultiplier(player)` | 캐릭터 x 아이템 x 효과 x 오라 x D8 연사 배수 |
| `VanillaMultipliers:GetPlayerRangeMultiplier(player)` | 바닐라 사거리 배수 (현재 D8만) |
| `VanillaMultipliers:GetPlayerSpeedMultiplier(player)` | 바닐라 이동 속도 배수 (현재 D8만) |
| `VanillaMultipliers:GetPlayerMultiplierSources(player, statType)` | 총합을 이루는 출처 목록 `{ key, value }` (`"Damage"`, `"Tears"`, `"Range"`, `"Speed"`) |
| `VanillaMultipliers:GetItemDamageMultiplier(player, itemID)` | 아이템 하나의 데미지 배수 |
| `VanillaMultipliers:GetItemFireRateMultiplier(player, itemID)` | 아이템 하나의 연사 배수 |
| `VanillaMultipliers:ResolveMultiplier(value, player)` | 숫자/함수/버전별 값을 현재 버전 기준 숫자로 변환 |

테이블: `CollectibleDamage`, `CharacterDamage`, `CollectibleFireRate`, `CharacterFireRate`,
`NullEffectFireRate`, `AuraDamage`, `AuraFireRate`.
각 값은 숫자, 숫자를 반환하는 `function(player)`(효과 없음은 `1` 반환), 또는 버전별 테이블입니다.
`["rep+"]`를 생략하면 Rep+에서도 `rep` 값을 씁니다.

```lua
local VM = StatsAPI.VanillaMultipliers

-- 두 버전 모두 같은 배수
VM.CollectibleDamage[CollectibleType.COLLECTIBLE_SACRED_HEART] = 2.3

-- 버전별로 다른 배수
VM.AuraDamage.starOfBethlehem = { rep = 1.8, ["rep+"] = 1.2 }

-- 조건이 있는 버전별 값 (Rep+는 rep 함수를 그대로 사용)
VM.CollectibleFireRate[CollectibleType.COLLECTIBLE_SOY_MILK] = {
    rep = function(player)
        if player:HasCollectible(CollectibleType.COLLECTIBLE_ALMOND_MILK) then return 1 end
        return 5.5
    end,
}

local player = Isaac.GetPlayer(0)
print(VM:GetGameVersion(), VM:GetPlayerDamageMultiplier(player), VM:GetPlayerFireRateMultiplier(player))
```

<a id="kr-3-runtime-flow"></a>
### 3) 내부 동작 순서

#### 3-1. 초기화

1. `main.lua`에서 `scripts/statsapi_core.lua` 로드
2. `statsapi_core.lua`에서 `StatsAPI` 전역 생성
3. `scripts/lib/stats.lua`, `scripts/lib/stats/*.lua`, `scripts/lib/vanilla_multipliers.lua`, `scripts/lib/damage_utils.lua` 로드
4. HUD 렌더 콜백 등록

#### 3-2. 등록 후 적용

1. 외부 모드가 `SetItem*` 호출
2. 내부에서 플레이어별 데이터 갱신 + `RecalculateStatMultiplier` 실행
3. 해당 스탯 캐시 갱신을 `pendingCache`에 큐잉
4. `MC_POST_UPDATE`에서 큐를 모아서 `AddCacheFlags` + `EvaluateItems` (두 시스템의 큐를 한 번에 처리)
5. `MC_EVALUATE_CACHE`에서 실제 스탯에 반영
6. 이 평가 도중에 등록된 값은 합계가 실제로 달라진 스탯만 다음 업데이트에서 다시 평가

#### 3-3. 저장/복원

- `MC_PRE_GAME_EXIT`와 새 층(`MC_POST_NEW_LEVEL`)에서 플레이어별 multiplier 데이터 저장 (목록에 없는 숨은 폼 포함)
- 런이 끝난 뒤 첫 `MC_POST_PLAYER_INIT`에서 지난 런의 데이터 초기화
  - 이때부터 `MC_POST_GAME_STARTED` 전까지 등록한 값(시작 아이템 등)은 새 런에서 유지됩니다.
- `MC_POST_GAME_STARTED`에서 현재 저장 칸의 설정을 다시 읽고
  - 새 런: 저장된 지난 런 데이터 폐기
  - 이어하기: 저장 데이터 로드 (이보다 먼저 등록한 unified 값은 저장된 값으로 대체)
  - 그 뒤 전체 캐시 재평가

<a id="kr-4-files"></a>
### 4) 파일별 역할

- `main.lua`
  - 코어 로더만 담당 (`require("scripts/statsapi_core")`)

- `scripts/statsapi_core.lua`
  - 전역 `StatsAPI` 생성
  - 로그/디버그/저장 시스템
  - 하위 모듈 로드
  - 종료 시와 새 층의 저장 콜백 등록

- `scripts/lib/stats.lua`
  - 핵심 로직
  - Unified multiplier 데이터 구조
  - `SetItem*`, `Remove*`, `Get*` API
  - 캐시 큐/적용(`MC_POST_UPDATE`, `MC_EVALUATE_CACHE`)
  - HUD 표시 렌더

- `scripts/lib/stats/*.lua`
  - 스탯별 적용 모듈(`damage`, `tears`, `fixed_tears`, `speed`, `range`, `luck`, `shot_speed`)
  - 공용 스탯 유틸(`shared.lua`)

- `scripts/lib/vanilla_multipliers.lua`
  - 바닐라 캐릭터/아이템/오라 데미지·연사 배율 표 (EID 기준, Rep/Rep+ 구분)
  - 스케일 계산용 유틸 함수

- `scripts/lib/damage_utils.lua`
  - `isSelfInflictedDamage(flags, source)` 제공
  - 피해 플래그/소스 기반 자해 판정 유틸

- `tests/`
  - 가짜 게임 API 위에서 모드 파일을 그대로 돌리는 회귀 시험. `python tests/test_statsapi.py` (`lupa` 필요)
  - 게임은 이 폴더를 읽지 않습니다.

- `watch.sh`
  - 파일이 바뀌면 `luamod`를 보내는 개발 도구. 게임에서 디버그 모드를 켜야 동작합니다
    (콘솔 `statutils_debug` 또는 Mod Config Menu).

<a id="kr-5-notes"></a>
### 5) 자주 헷갈리는 포인트

- `SetItemAddition`, `SetItemAdditiveMultiplier`는 누적형이라 반복 호출 시 계속 누적됩니다.
- `SetItemMultiplierDisabled`는 multiplier(`SetItemMultiplier`)에만 적용됩니다.
- `disabled` 상태는 저장/불러오기 시 유지됩니다.
- Mod Config Menu가 설치되어 있으면 `StatsAPI > Display > Multiplier HUD`에서 표시 ON/OFF, `HUD Display Mode`에서 `Last Multiplier / Final Multiplier / Both` 선택이 가능합니다.
- `StatsAPI > Timing`에서 `Hold To Show`, `Fade In`, `Fade Out`을 각각 초 단위로 조절할 수 있습니다.
- HUD 위치는 Isaac `Options.HUDOffset`을 따라가며, `StatsAPI > Display > HUD Offset X/Y`로 추가 미세 조정할 수 있습니다.
- 숫자 인자는 유한해야 합니다. 무한대나 NaN은 등록하지 않고 오류를 기록합니다.
- `RemoveItemAddition`은 addition만 지우는 함수가 아니라 additive multiplier도 같이 지웁니다.
- `statType` 오타/대소문자 불일치는 적용되지 않습니다.
- 외부 모드에서는 항상 `if not StatsAPI then return end` 체크를 먼저 두는 게 안전합니다.
