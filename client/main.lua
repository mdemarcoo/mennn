-- ============================================================
-- VINTAGE MATCHES — client/main.lua
-- Puente NUI, comandos, guardado/restauración de equipamiento
-- y gestión del foco de la interfaz.
-- ============================================================

local UI = {
    mode          = "hidden", -- hidden | menu | lobby | hud
    countdown     = false,
    openRequested = false,   -- true solo tras ejecutar /matches
    inMatchLobby  = false,   -- true mientras estás en el lobby de una partida
}

local SavedLoadout = nil

local function SendNUI(action, data)
    SendNUIMessage({ type = action, data = data })
end

-- ------------------------------------------------------------
-- Equipamiento previo (se guarda ANTES de entrar en una partida)
-- ------------------------------------------------------------
local function SaveLoadout()
    local ped = PlayerPedId()
    local _, weapon = GetCurrentPedWeapon(ped, true)
    local ammo = 0
    if weapon ~= 0 then
        ammo = GetAmmoInPedWeapon(ped, weapon)
    end
    SavedLoadout = {
        weapon  = weapon,
        ammo    = ammo,
        health  = GetEntityHealth(ped),
        armor   = GetPedArmour(ped),
    }
end

local function RestoreLoadout()
    if not SavedLoadout then return end
    local ped = PlayerPedId()
    if SavedLoadout.weapon and SavedLoadout.weapon ~= 0 then
        GiveWeaponToPed(ped, SavedLoadout.weapon, SavedLoadout.ammo, false, true)
        SetCurrentPedWeapon(ped, SavedLoadout.weapon, true)
    end
    SetEntityHealth(ped, SavedLoadout.health)
    SetPedArmour(ped, SavedLoadout.armor)
    SavedLoadout = nil
end

-- ------------------------------------------------------------
-- Estado de la UI
-- ------------------------------------------------------------
local function SetUIMode(mode)
    UI.mode = mode
    SendNUI('ui', mode)
    if mode == "menu" or mode == "lobby" then
        SetNuiFocus(true, true)
    else
        SetNuiFocus(false, false)
    end
end

-- Cerrar la interfaz (botón X, callback NUI o ESC).
-- En el lobby de una partida solo se oculta la UI: sigues dentro.
local function CloseUI()
    if UI.mode == "menu" then
        SetUIMode("hidden")
        TriggerServerEvent('vintage:closeMenu')
    elseif UI.mode == "lobby" then
        SetUIMode("hidden")
    end
end

-- ------------------------------------------------------------
-- Eventos server -> client
-- ------------------------------------------------------------
RegisterNetEvent('vintage:self', function(data)
    SendNUI('self', data)
end)

RegisterNetEvent('vintage:ui', function(mode)
    UI.openRequested = false
    if mode ~= "lobby" then
        UI.inMatchLobby = false
    end
    SetUIMode(mode)
end)

-- El menú SOLO se abre si el jugador lo pidió con /matches.
-- Los refrescos (requestLobby) actualizan datos sin abrir nada.
-- Si ya estás dentro del lobby de una partida, /matches reabre el
-- lobby (con READY/equipos) en lugar del menú.
RegisterNetEvent('vintage:lobby', function(data)
    SendNUI('lobby', data)
    if UI.openRequested then
        UI.openRequested = false
        if UI.inMatchLobby then
            SetUIMode("lobby")
        else
            SetUIMode("menu")
        end
    end
end)

RegisterNetEvent('vintage:joined', function(data)
    SendNUI('joined', data)
end)

RegisterNetEvent('vintage:match', function(data)
    if data.status == "lobby" then
        UI.inMatchLobby = true
        -- El creador se queda en el menú: CREAR MATCH muestra su lobby
        -- embebido (equipos, cambio de equipo e INICIAR MATCH).
        local stayInMenu = (data.createdBySource == data.me) and (UI.mode == "menu")
        if stayInMenu then
            data._keepView = true
            SendNUI('match', data)
        else
            -- Quien se unió a la partida de otro ve el lobby completo.
            -- Si el jugador cerró la interfaz con ESC, no se reabre sola:
            -- los datos se actualizan y /matches la reabre cuando quiera.
            if UI.mode ~= "hidden" then
                SetUIMode("lobby")
            end
            SendNUI('match', data)
        end
    else
        UI.inMatchLobby = false
        SetUIMode("hud")
        SendNUI('match', data)
    end
end)

RegisterNetEvent('vintage:countdown', function(n)
    SendNUI('countdown', n)
    if n == "GO" then
        UI.countdown = false
    else
        UI.countdown = true
    end
    SetUIMode("hud")
end)

RegisterNetEvent('vintage:timer', function(left)
    SendNUI('timer', left)
end)

RegisterNetEvent('vintage:roundStart', function(data)
    SendNUI('roundStart', data)
    -- Congelado desde que arranca la ronda hasta el ¡YA! (3·2·1)
    UI.countdown = true
end)

RegisterNetEvent('vintage:roundEnd', function(data)
    SendNUI('roundEnd', data)
end)

RegisterNetEvent('vintage:suddenDeath', function()
    SendNUI('suddenDeath', true)
end)

RegisterNetEvent('vintage:matchEnd', function(data)
    SendNUI('matchEnd', data)
end)

RegisterNetEvent('vintage:rematchUpdate', function(data)
    SendNUI('rematchUpdate', data)
end)

RegisterNetEvent('vintage:kill', function(data)
    SendNUI('kill', data)
end)

RegisterNetEvent('vintage:notify', function(msg, ntype)
    SendNUI('notify', { msg = msg, type = ntype or "info" })
end)

RegisterNetEvent('vintage:leftMatch', function(reason)
    RestoreLoadout()
    StopSpectate()
    UI.inMatchLobby = false
    -- "manual" y "resource stop" son estados internos, no mensajes de UI
    if reason == "manual" or reason == "resource stop" then reason = "" end
    SendNUI('leftMatch', reason or "")
    SetUIMode("hidden")
end)

RegisterNetEvent('vintage:ranking', function(data)
    SendNUI('ranking', data)
end)

RegisterNetEvent('vintage:seasons', function(data)
    SendNUI('seasons', data)
end)

-- ------------------------------------------------------------
-- NUI callbacks (botones de la interfaz)
-- ------------------------------------------------------------
RegisterNUICallback('action', function(data, cb)
    cb('ok')
    local action = data and data.action

    if action == "closeMenu" then
        CloseUI()
        return
    end

    if action == "createMatch" then
        SaveLoadout()
        TriggerServerEvent('vintage:createMatch', data.options)
    elseif action == "joinMatch" then
        SaveLoadout()
        TriggerServerEvent('vintage:joinMatch', data.matchId, data.password)
    elseif action == "leaveMatch" then
        TriggerServerEvent('vintage:leaveMatch')
    elseif action == "setTeam" then
        TriggerServerEvent('vintage:setTeam', data.team)
    elseif action == "ready" then
        TriggerServerEvent('vintage:ready')
    elseif action == "startMatch" then
        TriggerServerEvent('vintage:startMatch')
    elseif action == "rematch" then
        TriggerServerEvent('vintage:rematch')
    elseif action == "requestLobby" then
        TriggerServerEvent('vintage:requestLobby')
    elseif action == "requestRanking" then
        TriggerServerEvent('vintage:requestRanking', data.mode, data.seasonId)
    elseif action == "requestSeasons" then
        TriggerServerEvent('vintage:requestSeasons')
    end
end)

-- ------------------------------------------------------------
-- Comandos
-- ------------------------------------------------------------
RegisterCommand(Config.OpenCommand, function()
    -- Alterna: si la interfaz está abierta, la cierra (ESC también vale)
    if UI.mode == "menu" or UI.mode == "lobby" then
        CloseUI()
        return
    end
    UI.openRequested = true
    TriggerServerEvent('vintage:openMenu')
end, false)

RegisterCommand(Config.LeaveCommand, function()
    TriggerServerEvent('vintage:leaveMatch')
end, false)

-- ESC también se captura desde Lua: en algunos clientes la tecla no
-- llega al navegador NUI, así que aquí se cierra con total seguridad
-- y el jugador queda descongelado al instante.
CreateThread(function()
    while true do
        Wait(0)
        if UI.mode == "menu" or UI.mode == "lobby" then
            if IsControlJustPressed(0, 200) then -- INPUT_FRONTEND_CANCEL (ESC)
                CloseUI()
            end
        end
    end
end)

-- ------------------------------------------------------------
-- Bucle: congelar SOLO en el menú y durante el countdown (3·2·1·¡YA!),
-- descongelar SIEMPRE al salir del menú o al llegar el GO.
-- ------------------------------------------------------------
CreateThread(function()
    local wasFrozen = false
    while true do
        Wait(0)
        local ped = PlayerPedId()

        local wantFrozen = (UI.mode == "menu") or UI.countdown
        if wantFrozen ~= wasFrozen then
            wasFrozen = wantFrozen
            FreezeEntityPosition(ped, wantFrozen)
        end

        if wantFrozen then
            DisableControlAction(0, 24, true)  -- INPUT_ATTACK
            DisableControlAction(0, 25, true)  -- INPUT_AIM
            DisableControlAction(0, 140, true) -- INPUT_MELEE_ATTACK
            DisableControlAction(0, 141, true) -- INPUT_MELEE_ATTACK_ALT
        end
    end
end)

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end
    -- Garantía: al entrar al servidor NO se muestra nada y no hay foco NUI.
    -- La interfaz solo se abre al ejecutar /matches.
    UI.mode = "hidden"
    UI.countdown = false
    UI.inMatchLobby = false
    SetNuiFocus(false, false)
    SendNUI('ui', 'hidden')
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
end)
