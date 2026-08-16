-- ============================================================
-- VINTAGE MATCHES — client/spectate.lua
-- Modo espectador tras morir: cámara sobre compañeros vivos,
-- flechas ← / → para cambiar de objetivo. Sin interferencia.
-- ============================================================

local Spectate = {
    active  = false,
    targets = {},
    index   = 1,
    current = nil,
}

local function SendNUI(action, data)
    SendNUIMessage({ type = action, data = data })
end

local function SetTarget(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return end
    Spectate.current = source
    NetworkSetInSpectatorMode(true, ped)
    SendNUI('spectateInfo', { name = GetPlayerName(source) })
end

local function Cycle(dir)
    if #Spectate.targets == 0 then return end
    Spectate.index = Spectate.index + dir
    if Spectate.index > #Spectate.targets then Spectate.index = 1 end
    if Spectate.index < 1 then Spectate.index = #Spectate.targets end
    SetTarget(Spectate.targets[Spectate.index])
end

function StartSpectate(data)
    local targets = data and data.targets or {}
    Spectate.targets = targets
    Spectate.active = #targets > 0
    if not Spectate.active then return end

    -- Si el objetivo actual ya no es válido, reinicia
    local stillValid = false
    for _, s in ipairs(targets) do
        if s == Spectate.current then stillValid = true end
    end
    if not stillValid then
        Spectate.index = 1
        SetTarget(targets[1])
    elseif not Spectate.current then
        Spectate.index = 1
        SetTarget(targets[1])
    end
end

function StopSpectate()
    Spectate.active = false
    Spectate.current = nil
    NetworkSetInSpectatorMode(false, 0)
    SendNUI('spectateInfo', nil)
end

RegisterNetEvent('vintage:spectate', function(data)
    StartSpectate(data)
end)

RegisterNetEvent('vintage:exitSpectate', function()
    StopSpectate()
end)

CreateThread(function()
    while true do
        Wait(0)
        if Spectate.active then
            DisableControlAction(0, 24, true)  -- INPUT_ATTACK
            DisableControlAction(0, 25, true)  -- INPUT_AIM
            DisableControlAction(0, 21, true)  -- INPUT_SPRINT
            DisableControlAction(0, 22, true)  -- INPUT_JUMP
            DisableControlAction(0, 30, true)  -- INPUT_MOVE_LEFT_RIGHT
            DisableControlAction(0, 31, true)  -- INPUT_MOVE_UP_DOWN
            DisableControlAction(0, 32, true)  -- INPUT_MOVE_UP_ONLY
            DisableControlAction(0, 33, true)  -- INPUT_MOVE_DOWN_ONLY
            DisableControlAction(0, 140, true) -- INPUT_MELEE_ATTACK
            DisableControlAction(0, 141, true) -- INPUT_MELEE_ATTACK_ALT

            if IsControlJustPressed(0, 174) or IsControlJustPressed(0, 188) then -- ←
                Cycle(-1)
            elseif IsControlJustPressed(0, 175) or IsControlJustPressed(0, 189) then -- →
                Cycle(1)
            end
        end
    end
end)
