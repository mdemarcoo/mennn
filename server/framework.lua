-- ============================================================
-- VINTAGE MATCHES — server/framework.lua
-- Adaptador opcional de framework. Solo expone VM.Framework.GetName.
-- No mezcla lógica de matchmaking con lógica de framework.
-- ============================================================

VM.Framework = {}

local function DetectMode()
    if Config.Framework.mode and Config.Framework.mode ~= "auto" then
        return Config.Framework.mode
    end
    if GetResourceState('es_extended') == 'started' then
        return "esx"
    end
    if GetResourceState('qb-core') == 'started' then
        return "qbcore"
    end
    return "standalone"
end

-- Nombre del jugador según el framework (o nombre nativo de FiveM/Steam)
function VM.Framework.GetName(source)
    local mode = DetectMode()

    if mode == "esx" then
        local ok, name = pcall(function()
            local ESX = exports['es_extended']:getSharedObject()
            local xPlayer = ESX.GetPlayerFromId(source)
            return xPlayer and xPlayer.getName() or nil
        end)
        if ok and name then return name end
    elseif mode == "qbcore" then
        local ok, name = pcall(function()
            local QBCore = exports['qb-core']:GetCoreObject()
            local player = QBCore.Functions.GetPlayer(source)
            if player and player.PlayerData and player.PlayerData.charinfo then
                local ci = player.PlayerData.charinfo
                return (ci.firstname or "") .. " " .. (ci.lastname or "")
            end
            return nil
        end)
        if ok and name and name ~= " " then return name end
    end

    -- standalone / fallback: nombre nativo (Steam)
    return VM.GetName(source)
end

return VM.Framework
