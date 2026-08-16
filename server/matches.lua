-- ============================================================
-- VINTAGE MATCHES — server/matches.lua
-- Motor de matchmaking: creación/unión/salida, equipos, READY,
-- rondas, countdown, muertes, spectate, tiempo, límites,
-- ranking, temporadas, revancha y eventos de red.
-- Toda la lógica importante se valida en servidor.
-- ============================================================

local WeaponHashCache = {}

local function WeaponHash(name)
    if not WeaponHashCache[name] then
        WeaponHashCache[name] = GetHashKey(name)
    end
    return WeaponHashCache[name]
end

local function IsValidRounds(n)
    for _, v in ipairs(Config.Rounds) do
        if v == n then return true end
    end
    return false
end

-- ------------------------------------------------------------
-- Utilidades
-- ------------------------------------------------------------
function VM.GetMatch(id)
    return VM.Matches[id]
end

function VM.GetMatchByPlayer(source)
    local p = VM.Players[source]
    if p and p.matchId then
        return VM.Matches[p.matchId]
    end
    return nil
end

function VM.IsInMatch(source)
    return VM.GetMatchByPlayer(source) ~= nil
end

function VM.Teleport(source, pos)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 or not pos then return end
    SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
    if pos.w then
        SetEntityHeading(ped, pos.w)
    end
    SetEntityCollision(ped, true, true)
    ClearPedTasksImmediately(ped)
end

function VM.AllocateBucket()
    local b = VM.NextBucket
    while VM.BucketInUse[b] do
        b = b + 1
    end
    VM.BucketInUse[b] = true
    VM.NextBucket = b + 1
    return b
end

function VM.ReleaseBucket(b)
    VM.BucketInUse[b] = nil
end

function VM.BroadcastToMatch(match, event, data)
    for s in pairs(match.players) do
        TriggerClientEvent(event, s, data)
    end
end

function VM.TeamIndex(match, state)
    local list = match.teams[state.team]
    for i, s in ipairs(list) do
        if s.source == state.source then return i end
    end
    return 1
end

function VM.PickTeam(match)
    local maxPerTeam = match.maxPlayers / 2
    local a, b = #match.teams.A, #match.teams.B
    if a <= b then
        return (a < maxPerTeam) and "A" or "B"
    end
    return (b < maxPerTeam) and "B" or "A"
end

-- ------------------------------------------------------------
-- Creación
-- ------------------------------------------------------------
function VM.ValidateCreate(source, opts)
    opts = opts or {}
    if VM.IsInMatch(source) then
        return false, "Ya estás en una partida."
    end
    local mode = Config.Modes[opts.mode]
    if not mode then
        return false, "Modo inválido."
    end
    if not Config.Maps[opts.map] then
        return false, "Mapa inválido."
    end
    if not Config.Weapons[opts.weapon] then
        return false, "Arma inválida."
    end
    local rounds = tonumber(opts.rounds) or Config.DefaultRounds
    if not IsValidRounds(rounds) then
        return false, "Rondas inválidas."
    end
    local visibility = opts.visibility or "public"
    if visibility ~= "public" and visibility ~= "private" then
        return false, "Visibilidad inválida."
    end
    if visibility == "private" then
        local password = tostring(opts.password or "")
        if #password < Config.MinPasswordLength then
            return false, ("La contraseña debe tener al menos %d caracteres."):format(Config.MinPasswordLength)
        end
    end

    local active = 0
    for _, m in pairs(VM.Matches) do
        if m.status ~= "ended" then active = active + 1 end
    end
    if active >= (Config.Limits and Config.Limits.maxConcurrentMatches or 16) then
        return false, "Demasiadas partidas activas. Espera un momento."
    end

    return true
end

function VM.CreateMatchRaw(opts, sources)
    VM.MatchCounter = VM.MatchCounter + 1
    local mode = Config.Modes[opts.mode]
    local match = {
        id          = VM.MatchCounter,
        mode        = opts.mode,
        map         = opts.map,
        weapon      = opts.weapon,
        rounds      = opts.rounds,
        targetScore = math.ceil(opts.rounds / 2),
        maxPlayers  = mode.maxPlayers,
        visibility  = opts.visibility or "public",
        password    = opts.password or nil,
        bucket      = VM.AllocateBucket(),
        status      = "lobby",
        teams       = { A = {}, B = {} },
        players     = {},
        score       = { A = 0, B = 0 },
        round       = 0,
        roundEndAt  = 0,
        createdBy   = sources[1],
        createdByName = VM.Players[sources[1]] and VM.Players[sources[1]].name or "?",
        createdAt   = os.time(),
        thread      = nil,
        result      = nil,
        rematchVotes = {},
        boundWarn   = {},
        vehWarn     = {},
    }
    VM.Matches[match.id] = match
    match.thread = CreateThread(function() VM.MatchLoop(match) end)

    for _, s in ipairs(sources) do
        if VM.Players[s] and not VM.IsInMatch(s) then
            VM.AddPlayerToMatch(s, match, VM.PickTeam(match))
        end
    end
    return true, match.id
end

function VM.CreateMatch(source, opts)
    local ok, msg = VM.ValidateCreate(source, opts)
    if not ok then return false, msg end
    return VM.CreateMatchRaw(opts, { source })
end

-- ------------------------------------------------------------
-- Entrada / salida
-- ------------------------------------------------------------
function VM.AddPlayerToMatch(source, match, team)
    local p = VM.Players[source]
    if not p then return end

    local state = {
        source     = source,
        identifier = p.identifier,
        name       = p.name,
        avatar     = p.avatar,
        team       = team,
        ready      = false,
        alive      = true,
        kills      = 0,
        deaths     = 0,
        spectating = false,
    }
    match.players[source] = state
    table.insert(match.teams[team], state)
    p.matchId = match.id

    -- El jugador permanece en el mundo (bucket normal) hasta que el
    -- creador inicie la partida; el bucket se asigna en VM.StartRound.
    TriggerClientEvent('vintage:joined', source, { id = match.id, mine = match.createdBy == source })
    VM.Notify(source, ("Te has unido a la partida #%d (%s)"):format(match.id, Config.Modes[match.mode].label))
    VM.BroadcastLobbyList()

    -- Estado del lobby para el jugador:
    --  * el creador lo ve embebido en la pestaña CREAR MATCH;
    --  * quien se une a la partida de otro entra directamente al lobby.
    local data = VM.GetMatchState(match)
    data.me = source
    TriggerClientEvent('vintage:match', source, data)
end

function VM.JoinMatch(source, matchId, password)
    if VM.IsInMatch(source) then
        return false, "Ya estás en una partida."
    end
    local match = VM.Matches[tonumber(matchId)]
    if not match then
        return false, "La partida no existe."
    end
    if match.status ~= "lobby" then
        return false, "La partida ya ha empezado."
    end
    if #match.players >= match.maxPlayers then
        return false, "La partida está llena."
    end
    if match.visibility == "private" then
        if not password or tostring(password) ~= match.password then
            return false, "Contraseña incorrecta."
        end
    end

    VM.AddPlayerToMatch(source, match, VM.PickTeam(match))
    VM.Log("info", ("%s se unió a la partida #%d (equipo %s)")
        :format(VM.Players[source].name, match.id, VM.GetMatchByPlayer(source).team))
    return true, match.id
end

-- Limpieza completa del jugador (sin re-validar partida)
function VM.ForceLeave(source, msg)
    local match = VM.GetMatchByPlayer(source)
    if not match then return end

    match.players[source] = nil
    for team, list in pairs(match.teams) do
        for i, s in ipairs(list) do
            if s.source == source then
                table.remove(list, i)
                break
            end
        end
    end
    if VM.Players[source] then
        VM.Players[source].matchId = nil
    end

    -- En el lobby el jugador nunca salió del mundo: no se le teletransporta.
    -- Solo se limpia (bucket/armas/spawn) si estaba dentro del arena.
    if match.status ~= "lobby" then
        SetPlayerRoutingBucket(source, Config.DefaultBucket)
        local ped = GetPlayerPed(source)
        FreezeEntityPosition(ped, false)
        SetPlayerInvincible(source, false)
        RemoveAllPedWeapons(ped, true)
        VM.Teleport(source, Config.DefaultSpawn)
    end
    TriggerClientEvent('vintage:leftMatch', source, msg or "")
end

function VM.LeaveMatch(source, reason)
    local match = VM.GetMatchByPlayer(source)
    if not match then
        if reason ~= "drop" then
            VM.Notify(source, "No estás en ninguna partida.")
        end
        return false
    end

    local state = match.players[source]
    local name = state and state.name or GetPlayerName(source) or "?"

    -- Limpieza básica
    match.players[source] = nil
    for team, list in pairs(match.teams) do
        for i, s in ipairs(list) do
            if s.source == source then
                table.remove(list, i)
                break
            end
        end
    end
    if VM.Players[source] then
        VM.Players[source].matchId = nil
    end

    if reason ~= "drop" then
        -- En el lobby el jugador nunca salió del mundo: no se le teletransporta.
        -- Solo se limpia (bucket/armas/spawn) si estaba dentro del arena.
        if match.status ~= "lobby" then
            SetPlayerRoutingBucket(source, Config.DefaultBucket)
            local ped = GetPlayerPed(source)
            FreezeEntityPosition(ped, false)
            SetPlayerInvincible(source, false)
            RemoveAllPedWeapons(ped, true)
            VM.Teleport(source, Config.DefaultSpawn)
        end
        TriggerClientEvent('vintage:leftMatch', source, reason or "")
    end

    -- Estado de la partida tras la salida
    if match.status == "lobby" then
        if next(match.players) == nil then
            VM.DestroyMatch(match, "empty")
        elseif match.createdBy == source then
            -- Si el creador abandona el lobby antes de iniciar, la partida
            -- se cancela (si no, nadie podría iniciarla).
            VM.DestroyMatch(match, "creator-left")
        else
            VM.BroadcastLobbyList()
        end
    elseif match.status == "countdown" then
        if #match.teams.A == 0 or #match.teams.B == 0 then
            VM.EndMatch(match, #match.teams.A == 0 and "B" or "A")
        else
            VM.BroadcastMatch(match)
        end
    elseif match.status == "live" then
        if #match.teams.A == 0 or #match.teams.B == 0 then
            VM.EndRound(match, #match.teams.A == 0 and "B" or "A")
        else
            VM.BroadcastMatch(match)
        end
    elseif match.status == "intermission" then
        VM.BroadcastMatch(match)
    elseif match.status == "ended" then
        match.rematchVotes[source] = nil
        if next(match.players) == nil then
            VM.DestroyMatch(match, "all-left")
        end
    end

    VM.Log("info", ("%s salió de la partida #%d (%s)"):format(name, match.id, reason or "manual"))
    return true
end

function VM.DestroyMatch(match, reason, keepPlayers)
    if VM.Matches[match.id] ~= match then return end
    VM.Matches[match.id] = nil
    VM.ReleaseBucket(match.bucket)

    if not keepPlayers then
        local sources = {}
        for s in pairs(match.players) do
            sources[#sources + 1] = s
        end
        for _, s in ipairs(sources) do
            VM.ForceLeave(s, "La partida se ha cerrado.")
        end
        VM.BroadcastLobbyList()
    end
    VM.Log("info", ("Partida #%d destruida (%s)"):format(match.id, reason or "desconocido"))
end

-- ------------------------------------------------------------
-- Equipos y READY
-- ------------------------------------------------------------
function VM.SetTeam(source, team)
    local match = VM.GetMatchByPlayer(source)
    if not match then return false, "No estás en ninguna partida." end
    if match.status ~= "lobby" then return false, "Solo puedes cambiar de equipo en el lobby." end

    local state = match.players[source]
    if team ~= "A" and team ~= "B" then return false, "Equipo inválido." end
    if state.team == team then return false, "Ya estás en ese equipo." end

    local maxPerTeam = match.maxPlayers / 2
    if #match.teams[team] >= maxPerTeam then
        return false, "El equipo está lleno."
    end

    local from = match.teams[state.team]
    for i, s in ipairs(from) do
        if s.source == source then
            table.remove(from, i)
            break
        end
    end
    state.team = team
    state.ready = false -- anti-exploit: cambiar de equipo reinicia READY
    table.insert(match.teams[team], state)
    VM.BroadcastMatch(match)
    return true
end

function VM.ToggleReady(source)
    local match = VM.GetMatchByPlayer(source)
    if not match then return false, "No estás en ninguna partida." end
    if match.status ~= "lobby" then return false, "La partida ya ha empezado." end

    local state = match.players[source]
    state.ready = not state.ready
    VM.BroadcastMatch(match)
    return true, state.ready
end

-- Inicia la partida SOLO el creador y SOLO cuando cada equipo cumple
-- el formato seleccionado. Al iniciar se BLOQUEAN los equipos (SetTeam
-- solo funciona en estado lobby) y arranca el countdown (3·2·1·¡YA!).
function VM.StartMatch(match)
    if match.status ~= "lobby" then return end
    local maxPerTeam = match.maxPlayers / 2
    if #match.teams.A < maxPerTeam or #match.teams.B < maxPerTeam then return end

    match.status = "countdown"
    match.round = 1
    VM.BroadcastMatch(match) -- los clientes cierran el menú y muestran el HUD
    VM.StartRound(match)
end

-- ------------------------------------------------------------
-- Rondas
-- ------------------------------------------------------------
function VM.StartRound(match)
    if match.status ~= "countdown" then return end

    local map = Config.Maps[match.map]
    local weaponCfg = Config.Weapons[match.weapon]

    for _, s in pairs(match.players) do
        local ped = GetPlayerPed(s.source)
        if ped and ped ~= 0 then
            SetPlayerRoutingBucket(s.source, match.bucket)
            SetEntityHealth(ped, 200)
            ClearPedTasksImmediately(ped)
            local spawn = map.teams[s.team][VM.TeamIndex(match, s)]
            if spawn then VM.Teleport(s.source, spawn) end
            FreezeEntityPosition(ped, true)
            SetPlayerInvincible(s.source, true)
            RemoveAllPedWeapons(ped, true)
            GiveWeaponToPed(ped, WeaponHash(weaponCfg.weapon), weaponCfg.ammo, false, true)
        end
        s.alive = true
        s.spectating = false
        TriggerClientEvent('vintage:exitSpectate', s.source)
    end

    VM.BroadcastToMatch(match, 'vintage:roundStart', {
        round  = match.round,
        scoreA = match.score.A,
        scoreB = match.score.B,
    })

    local total = Config.CountdownSeconds or 3
    for i = total, 1, -1 do
        VM.BroadcastToMatch(match, 'vintage:countdown', i)
        Wait(1000)
    end

    -- La partida puede haberse cancelado/terminado durante el countdown
    if VM.Matches[match.id] ~= match or match.status ~= "countdown" then return end

    VM.BroadcastToMatch(match, 'vintage:countdown', "GO")
    for _, s in pairs(match.players) do
        local ped = GetPlayerPed(s.source)
        if ped and ped ~= 0 then
            FreezeEntityPosition(ped, false)
            SetPlayerInvincible(s.source, false)
        end
    end

    match.status = "live"
    match.roundEndAt = (Config.MaxMatchTime or 0) > 0 and (os.time() + Config.MaxMatchTime) or 0
    match.suddenDeath = false
    VM.Log("info", ("Partida #%d: ronda %d en curso"):format(match.id, match.round))
end

function VM.EndRound(match, winner)
    if match.status ~= "live" then return end

    if winner then
        match.score[winner] = match.score[winner] + 1
    end
    match.status = "intermission"
    match.suddenDeath = false

    VM.BroadcastToMatch(match, 'vintage:roundEnd', {
        winner = winner,
        scoreA = match.score.A,
        scoreB = match.score.B,
        round  = match.round,
        nextIn = Config.IntermissionTime or 5,
    })

    if match.score.A >= match.targetScore or match.score.B >= match.targetScore then
        VM.EndMatch(match, (match.score.A >= match.targetScore) and "A" or "B")
        return
    end

    Wait((Config.IntermissionTime or 5) * 1000)
    if VM.Matches[match.id] ~= match or match.status ~= "intermission" then return end

    match.round = match.round + 1
    match.status = "countdown"
    VM.BroadcastMatch(match)
    VM.StartRound(match)
end

function VM.EndMatch(match, winner)
    if match.status == "ended" then return end
    match.status = "ended"
    match.result = winner
    match.endedAt = os.time()

    local map = Config.Maps[match.map]

    for _, s in pairs(match.players) do
        local ped = GetPlayerPed(s.source)
        if ped and ped ~= 0 then
            FreezeEntityPosition(ped, false)
            SetPlayerInvincible(s.source, false)
            RemoveAllPedWeapons(ped, true)
        end
        TriggerClientEvent('vintage:exitSpectate', s.source)
        if map.endSpawn then VM.Teleport(s.source, map.endSpawn) end

        local won = (s.team == winner)
        local xp = (won and Config.XP.win or Config.XP.loss) + s.kills * Config.XP.kill
        DB.AddResult(s.identifier, s.name, match.mode, won, s.kills, s.deaths, xp)

        local playersData = {}
        for _, st in pairs(match.players) do
            playersData[#playersData + 1] = {
                source = st.source,
                name   = st.name,
                avatar = st.avatar,
                team   = st.team,
                kills  = st.kills,
                deaths = st.deaths,
            }
        end
        TriggerClientEvent('vintage:matchEnd', s.source, {
            winnerTeam = winner,
            scoreA     = match.score.A,
            scoreB     = match.score.B,
            matchId    = match.id,
            myTeam     = s.team,
            players    = playersData,
        })
    end

    DB.SaveMatch(match, winner)
    VM.EventLog("Partida terminada #" .. match.id, {
        ("Modo: %s | Mapa: %s | Arma: %s | Best of %d")
            :format(Config.Modes[match.mode].label, map.label, Config.Weapons[match.weapon].label, match.rounds),
        ("Resultado: Equipo %s %d-%d"):format(winner, match.score.A, match.score.B),
    })
    VM.Log("info", ("Partida #%d terminó. Ganador: equipo %s (%d-%d)")
        :format(match.id, winner, match.score.A, match.score.B))
end

-- ------------------------------------------------------------
-- Muertes (evento del juego, validado en servidor)
-- ------------------------------------------------------------
function VM.HandleDeath(victim, killer, cause)
    local match = VM.GetMatchByPlayer(victim)
    if not match or match.status ~= "live" then return end

    local vState = match.players[victim]
    if not vState or not vState.alive then return end

    vState.alive = false
    vState.deaths = vState.deaths + 1

    local validKiller = killer and killer ~= victim
        and match.players[killer] and match.players[killer].team ~= vState.team
        and match.players[killer].alive

    local killerName = nil
    local killerTeam = nil
    if validKiller then
        local kState = match.players[killer]
        kState.kills = kState.kills + 1
        killerName = kState.name
        killerTeam = kState.team
    end

    VM.BroadcastToMatch(match, 'vintage:kill', {
        killer = killerName,
        victim = vState.name,
        killerTeam = killerTeam,
    })

    -- Spectate para el muerto y actualización de los espectadores del equipo
    local function TargetsFor(team)
        local t = {}
        for s, st in pairs(match.players) do
            if st.team == team and st.alive then
                t[#t + 1] = s
            end
        end
        if #t == 0 then
            for s, st in pairs(match.players) do
                if st.alive then t[#t + 1] = s end
            end
        end
        return t
    end

    TriggerClientEvent('vintage:spectate', victim, { targets = TargetsFor(vState.team) })

    for s, st in pairs(match.players) do
        if st.team == vState.team and not st.alive and s ~= victim then
            TriggerClientEvent('vintage:spectate', s, { targets = TargetsFor(vState.team) })
        end
    end

    VM.BroadcastMatch(match)

    -- ¿Ronda terminada?
    local function TeamDead(team)
        for _, st in ipairs(match.teams[team]) do
            if st.alive then return false end
        end
        return true
    end
    if TeamDead("A") then VM.EndRound(match, "B") end
    if TeamDead("B") then VM.EndRound(match, "A") end
end

-- Muerte vía evento nativo del juego
AddEventHandler('gameEventTriggered', function(name, data)
    if name ~= 'CEventPedDied' or not data then return end

    local pedA = data[1]
    local pedB = data[2]
    local srcA = GetPlayerFromPed(pedA)
    local srcB = GetPlayerFromPed(pedB)

    local victim, killer
    if srcA and VM.GetMatchByPlayer(srcA) then
        victim = srcA
        killer = (srcB and VM.GetMatchByPlayer(srcB)) and srcB or nil
    elseif srcB and VM.GetMatchByPlayer(srcB) then
        victim = srcB
        killer = (srcA and VM.GetMatchByPlayer(srcA)) and srcA or nil
    end

    if victim then
        VM.HandleDeath(victim, killer, "pvp")
    end
end)

-- ------------------------------------------------------------
-- Bucle de partida (timer, bounds, vehículos, limpieza)
-- ------------------------------------------------------------
function VM.HandleRoundTimeout(match)
    if match.status ~= "live" then return end

    local mode = Config.RoundTimeoutMode or "alive_count"

    if mode == "sudden_death" then
        if not match.suddenDeath then
            match.suddenDeath = true
            match.roundEndAt = os.time() + 60
            VM.BroadcastToMatch(match, 'vintage:suddenDeath', true)
            VM.BroadcastToMatch(match, 'vintage:notify', "MUERTE SÚBITA — la siguiente baja decide la ronda.", "warn")
        else
            match.roundEndAt = os.time() + 60
        end
        return
    end

    local function CountAlive(team)
        local n = 0
        for _, st in ipairs(match.teams[team]) do
            if st.alive then n = n + 1 end
        end
        return n
    end

    local a, b = CountAlive("A"), CountAlive("B")
    local winner
    if a > b then
        winner = "A"
    elseif b > a then
        winner = "B"
    end
    if mode == "draw" then
        winner = nil
    end

    VM.BroadcastToMatch(match, 'vintage:notify', "Tiempo agotado.", "warn")
    VM.EndRound(match, winner)
end

function VM.CheckBounds(match)
    if not Config.Bounds or not Config.Bounds.enabled then return end
    local map = Config.Maps[match.map]
    local b = map.bounds
    if not b then return end

    local min, max = b.min, b.max
    for _, st in pairs(match.players) do
        local ped = GetPlayerPed(st.source)
        local coords = GetEntityCoords(ped)
        if coords and ped and ped ~= 0 then
            local inside = coords.x >= min.x and coords.x <= max.x
                and coords.y >= min.y and coords.y <= max.y
                and coords.z >= min.z and coords.z <= max.z
            if not inside then
                local mode = Config.Bounds.mode or "warn"
                if mode == "warn" then
                    local now = os.time()
                    if not match.boundWarn[st.source] or now - match.boundWarn[st.source] >= (Config.Bounds.warnInterval or 5) then
                        match.boundWarn[st.source] = now
                        VM.Notify(st.source, "Estás fuera de los límites del mapa. Vuelve a la zona de combate.", "warn")
                    end
                elseif mode == "return" then
                    local spawn = map.teams[st.team][VM.TeamIndex(match, st)]
                    if spawn then VM.Teleport(st.source, spawn) end
                elseif mode == "eliminate" then
                    VM.HandleDeath(st.source, nil, "bounds")
                end
            end
        end
    end
end

function VM.CheckVehicles(match)
    if Config.AllowVehicles then return end
    for _, st in pairs(match.players) do
        local ped = GetPlayerPed(st.source)
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            if not match.vehWarn[st.source] then
                match.vehWarn[st.source] = true
                VM.Notify(st.source, "Vehículos no permitidos en el matchmaking.", "warn")
            end
            local ok = pcall(TaskLeaveVehicle, ped, veh, 16)
            if ok then
                SetTimeout(1500, function()
                    if DoesEntityExist(veh) and GetVehiclePedIsIn(GetPlayerPed(st.source), false) ~= veh then
                        DeleteEntity(veh)
                    end
                end)
            else
                DeleteEntity(veh)
            end
        end
    end
end

function VM.MatchLoop(match)
    while VM.Matches[match.id] == match do
        Wait(1000)

        if match.status == "lobby" then
            if #match.players == 0 and os.time() - match.createdAt > (Config.Limits and Config.Limits.lobbyTimeout or 300) then
                VM.DestroyMatch(match, "lobby-timeout")
            end

        elseif match.status == "live" then
            if match.roundEndAt > 0 and os.time() >= match.roundEndAt then
                VM.HandleRoundTimeout(match)
            end
            VM.CheckBounds(match)
            VM.CheckVehicles(match)
            local left = math.max(0, match.roundEndAt - os.time())
            VM.BroadcastToMatch(match, 'vintage:timer', left)

        elseif match.status == "ended" then
            if os.time() - match.endedAt > 60 then
                VM.DestroyMatch(match, "grace")
            end
        end
    end
end

-- ------------------------------------------------------------
-- Revancha
-- ------------------------------------------------------------
function VM.RematchVote(source)
    local match = VM.GetMatchByPlayer(source)
    if not match or match.status ~= "ended" then
        return false, "No hay partida finalizada."
    end

    match.rematchVotes[source] = true

    local all = true
    for s in pairs(match.players) do
        if not match.rematchVotes[s] then
            all = false
            break
        end
    end

    if all and next(match.players) then
        VM.RestartMatch(match)
        return true, "rematch"
    end

    local votes = 0
    for _ in pairs(match.rematchVotes) do votes = votes + 1 end
    local total = 0
    for _ in pairs(match.players) do total = total + 1 end
    VM.BroadcastToMatch(match, 'vintage:rematchUpdate', {
        votes = votes,
        total = total,
    })
    return true
end

function VM.RestartMatch(match)
    if match.status ~= "ended" then return end

    local sources = {}
    for s in pairs(match.players) do
        sources[#sources + 1] = s
    end
    if #sources == 0 then return end

    local opts = {
        mode       = match.mode,
        map        = match.map,
        weapon     = match.weapon,
        rounds     = match.rounds,
        visibility = match.visibility,
        password   = match.password,
    }
    local oldId = match.id
    local bucket = match.bucket

    VM.DestroyMatch(match, "rematch", true)

    local ok, id = VM.CreateMatchRaw(opts, sources)
    if ok then
        VM.Log("info", ("Revancha creada: partida #%d → #%d (bucket %d)"):format(oldId, id, bucket))
        for _, s in ipairs(sources) do
            TriggerClientEvent('vintage:ui', s, "lobby")
        end
    end
end

-- ------------------------------------------------------------
-- Datos para la UI (nunca incluye Steam/Discord IDs)
-- ------------------------------------------------------------
function VM.GetMatchState(match)
    local players = {}
    for _, st in pairs(match.players) do
        players[#players + 1] = {
            source     = st.source,
            name       = st.name,
            avatar     = st.avatar,
            team       = st.team,
            ready      = st.ready,
            alive      = st.alive,
            kills      = st.kills,
            deaths     = st.deaths,
            spectating = st.spectating,
        }
    end
    table.sort(players, function(a, b)
        if a.team == b.team then return a.source < b.source end
        return a.team < b.team
    end)

    return {
        id          = match.id,
        me          = nil, -- rellenado por BroadcastMatch por jugador
        mode        = match.mode,
        modeLabel   = Config.Modes[match.mode].label,
        map         = match.map,
        mapLabel    = Config.Maps[match.map].label,
        weapon      = match.weapon,
        weaponLabel = Config.Weapons[match.weapon].label,
        rounds      = match.rounds,
        targetScore = match.targetScore,
        maxPlayers  = match.maxPlayers,
        maxPerTeam  = match.maxPlayers / 2,
        visibility  = match.visibility,
        status      = match.status,
        score       = { A = match.score.A, B = match.score.B },
        round       = match.round,
        players     = players,
        createdByName = match.createdByName,
        createdBySource = match.createdBy,
    }
end

local function ShallowCopy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

function VM.BroadcastMatch(match)
    local base = VM.GetMatchState(match)
    for s in pairs(match.players) do
        local data = ShallowCopy(base)
        data.me = s
        TriggerClientEvent('vintage:match', s, data)
    end
end

-- Refresca la lista JUGAR de todos los jugadores conectados
function VM.BroadcastLobbyList()
    for src in pairs(VM.Players) do
        TriggerClientEvent('vintage:lobby', src, VM.GetLobbyData(src))
    end
end

function VM.GetLobbyData(source)
    local list = {}
    local ids = {}
    for id in pairs(VM.Matches) do ids[#ids + 1] = id end
    table.sort(ids)

    for _, id in ipairs(ids) do
        local m = VM.Matches[id]
        local avatars = {}
        for _, st in pairs(m.players) do
            if st.avatar then avatars[#avatars + 1] = st.avatar end
            if #avatars >= 4 then break end
        end
        list[#list + 1] = {
            id            = m.id,
            mode          = m.mode,
            modeLabel     = Config.Modes[m.mode].label,
            modeDesc      = Config.Modes[m.mode].desc,
            mapLabel      = Config.Maps[m.map].label,
            map           = m.map,
            weaponLabel   = Config.Weapons[m.weapon].label,
            weaponIcon    = Config.Weapons[m.weapon].icon or "pistol",
            rounds        = m.rounds,
            count         = #m.players,
            maxPlayers    = m.maxPlayers,
            locked        = m.visibility == "private",
            status        = m.status,
            createdByName = m.createdByName,
            avatars       = avatars,
            isCreator     = m.createdBy == source,
            isMember      = m.players[source] ~= nil,
            canStart      = m.createdBy == source and m.status == "lobby"
                and #m.teams.A >= (m.maxPlayers / 2) and #m.teams.B >= (m.maxPlayers / 2),
        }
    end

    local p = VM.Players[source]
    return {
        matches = list,
        self = {
            name   = p and p.name or VM.GetName(source),
            avatar = p and p.avatar or nil,
            xp     = p and p.xp or 0,
            level  = p and p.level or 1,
        },
        options = VM.GetCreateOptions(),
    }
end

-- ¿El creador puede iniciar esta partida?
-- Formato obligatorio: cada equipo debe tener exactamente la mitad
-- del máximo (2v2 = 2 en cada equipo, 3v3 = 3 en cada equipo...).
function VM.CanStartMatch(source, match)
    if not match then return false, "No estás en ninguna partida." end
    if match.status ~= "lobby" then return false, "La partida ya ha empezado." end
    if match.createdBy ~= source then return false, "Solo el creador puede iniciar la partida." end
    local maxPerTeam = match.maxPlayers / 2
    if #match.teams.A < maxPerTeam or #match.teams.B < maxPerTeam then
        return false, ("Los equipos no están completos: necesitas %d jugadores en cada equipo para empezar."):format(maxPerTeam)
    end
    return true
end

-- Opciones del formulario de creación (desde config.lua)
function VM.GetCreateOptions()
    local modes = {}
    for k, v in pairs(Config.Modes) do
        modes[#modes + 1] = { key = k, label = v.label, desc = v.desc or "", players = v.maxPlayers }
    end
    table.sort(modes, function(a, b) return a.players < b.players end)

    local maps = {}
    for k, v in pairs(Config.Maps) do
        maps[#maps + 1] = { key = k, label = v.label }
    end
    table.sort(maps, function(a, b) return a.label < b.label end)

    local weapons = {}
    for k, v in pairs(Config.Weapons) do
        weapons[#weapons + 1] = { key = k, label = v.label, icon = v.icon or "pistol" }
    end
    table.sort(weapons, function(a, b) return a.label < b.label end)

    return {
        modes   = modes,
        maps    = maps,
        weapons = weapons,
        rounds  = Config.Rounds,
    }
end

function VM.RequestRanking(source, mode, seasonId)
    mode = mode or "general"
    local rows = DB.GetRanking(mode, seasonId or nil, 50)
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = {
            pos    = i,
            name   = r.name,
            avatar = r.avatar,
            xp     = tonumber(r.xp) or 0,
            wins   = tonumber(r.wins) or 0,
            losses = tonumber(r.losses) or 0,
            kills  = tonumber(r.kills) or 0,
            deaths = tonumber(r.deaths) or 0,
        }
    end
    TriggerClientEvent('vintage:ranking', source, {
        mode    = mode,
        seasonId = seasonId,
        rows    = out,
    })
end

-- ------------------------------------------------------------
-- Eventos de red (client -> server)
-- ------------------------------------------------------------
RegisterNetEvent('vintage:openMenu', function()
    local source = source
    VM.EnsurePlayer(source)
    local match = VM.GetMatchByPlayer(source)
    if match and match.status ~= "lobby" then
        VM.Notify(source, "No puedes abrir el menú durante una partida en curso.")
        return
    end
    TriggerClientEvent('vintage:lobby', source, VM.GetLobbyData(source))
    -- Si ya estás dentro del lobby de una partida, envía también su
    -- estado para que /matches reabra el lobby con los datos cargados.
    if match and match.status == "lobby" then
        local data = VM.GetMatchState(match)
        data.me = source
        TriggerClientEvent('vintage:match', source, data)
    end
end)

RegisterNetEvent('vintage:closeMenu', function() end)

RegisterNetEvent('vintage:requestLobby', function()
    local source = source
    VM.EnsurePlayer(source)
    TriggerClientEvent('vintage:lobby', source, VM.GetLobbyData(source))
end)

RegisterNetEvent('vintage:createMatch', function(opts)
    local source = source
    VM.EnsurePlayer(source)
    local ok, res = VM.CreateMatch(source, opts)
    if ok then
        local match = VM.Matches[res]
        VM.Notify(source, ("Partida #%d creada. Espera a que se una toda la gente y pulsa INICIAR MATCH."):format(match.id))
        TriggerClientEvent('vintage:lobby', source, VM.GetLobbyData(source))
        VM.Log("info", ("Partida #%d creada por %s (%s | %s | %s | best of %d)")
            :format(match.id, match.createdByName, Config.Modes[match.mode].label,
                Config.Maps[match.map].label, Config.Weapons[match.weapon].label, match.rounds))
    else
        VM.Notify(source, res)
    end
end)

RegisterNetEvent('vintage:joinMatch', function(matchId, password)
    local source = source
    VM.EnsurePlayer(source)
    local ok, res = VM.JoinMatch(source, matchId, password)
    if ok then
        TriggerClientEvent('vintage:lobby', source, VM.GetLobbyData(source))
    else
        VM.Notify(source, res)
    end
end)

RegisterNetEvent('vintage:startMatch', function()
    local source = source
    local match = VM.GetMatchByPlayer(source)
    local ok, msg = VM.CanStartMatch(source, match)
    if not ok then
        VM.Notify(source, msg)
        return
    end
    VM.StartMatch(match)
    VM.Log("info", ("Partida #%d iniciada por el creador %s"):format(match.id, VM.Players[source] and VM.Players[source].name or "?"))
end)

RegisterNetEvent('vintage:leaveMatch', function()
    local source = source
    VM.LeaveMatch(source, "manual")
end)

RegisterNetEvent('vintage:setTeam', function(team)
    local source = source
    local ok, msg = VM.SetTeam(source, team)
    if not ok then VM.Notify(source, msg) end
end)

RegisterNetEvent('vintage:ready', function()
    local source = source
    local ok, msg = VM.ToggleReady(source)
    if not ok then VM.Notify(source, msg) end
end)

RegisterNetEvent('vintage:rematch', function()
    local source = source
    local ok, msg = VM.RematchVote(source)
    if not ok then VM.Notify(source, msg) end
end)

RegisterNetEvent('vintage:requestRanking', function(mode, seasonId)
    local source = source
    VM.EnsurePlayer(source)
    VM.RequestRanking(source, mode, seasonId)
end)

RegisterNetEvent('vintage:requestSeasons', function()
    local source = source
    TriggerClientEvent('vintage:seasons', source, DB.GetSeasons())
end)
