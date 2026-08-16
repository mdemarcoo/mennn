-- ============================================================
-- VINTAGE MATCHES — server/db.lua
-- Persistencia con oxmysql/MySQL. Si oxmysql no está cargado,
-- el recurso sigue funcionando SIN persistencia (con un aviso).
-- ============================================================

DB = {} -- global: lo usan main.lua, matches.lua y discord.lua

local function Available()
    return MySQL ~= nil
end

local function SplitSql(content)
    -- Quita las líneas de comentario y divide por ';'
    local cleaned = {}
    for line in content:gmatch("[^\r\n]+") do
        local t = line:gsub("^%s+", ""):gsub("%s+$", "")
        if not t:match("^%-%-") then
            cleaned[#cleaned + 1] = line
        end
    end
    local text = table.concat(cleaned, "\n")
    local stmts = {}
    for stmt in text:gmatch("[^;]+") do
        stmt = stmt:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
        if stmt ~= "" then
            stmts[#stmts + 1] = stmt
        end
    end
    return stmts
end

-- Crea las tablas automáticamente desde sql/vintage_matches.sql
function DB.Init()
    if not Available() then
        print("^1[vintage_matches] oxmysql NO disponible: el recurso funcionará SIN persistencia.^0")
        print("^3[vintage_matches] Instala y arranca oxmysql ANTES de este recurso para guardar stats/ranking/avatares.^0")
        return
    end

    local content = LoadResourceFile(GetCurrentResourceName(), "sql/vintage_matches.sql")
    if content then
        for _, stmt in ipairs(SplitSql(content)) do
            local ok, err = pcall(MySQL.execute.await, stmt)
            if not ok then
                VM.Log("error", "Error creando tablas: " .. tostring(err))
            end
        end
    end

    -- Siembra de la temporada inicial
    local ok, rows = pcall(MySQL.query.await, "SELECT COUNT(*) AS n FROM vintage_seasons WHERE active = 1")
    if ok and rows and rows[1] and rows[1].n == 0 then
        pcall(MySQL.insert.await, "INSERT INTO vintage_seasons (name) VALUES (?)", { Config.Season.name })
        VM.Log("info", "Temporada inicial creada: " .. Config.Season.name)
    end
end

function DB.GetPlayer(identifier)
    if not Available() then return nil end
    local ok, rows = pcall(MySQL.query.await,
        "SELECT * FROM vintage_players WHERE identifier = ?", { identifier })
    if ok and rows and rows[1] then
        return rows[1]
    end
    return nil
end

function DB.UpsertIdentity(identifier, name, discordId)
    if not Available() then return end
    pcall(MySQL.update.await, [[
        INSERT INTO vintage_players (identifier, name, discord_id)
        VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE
            name = VALUES(name),
            discord_id = COALESCE(VALUES(discord_id), discord_id)
    ]], { identifier, name, discordId })
end

function DB.UpsertAvatar(identifier, discordId, url)
    if not Available() then return end
    pcall(MySQL.update.await,
        "UPDATE vintage_players SET discord_id = ?, discord_avatar = ?, avatar_updated = ? WHERE identifier = ?",
        { discordId, url, os.time(), identifier })
end

function DB.GetActiveSeasonId()
    if not Available() then return nil end
    local ok, rows = pcall(MySQL.query.await,
        "SELECT id FROM vintage_seasons WHERE active = 1 ORDER BY id DESC LIMIT 1")
    if ok and rows and rows[1] then
        return rows[1].id
    end
    return nil
end

function DB.GetSeasons()
    if not Available() then return {} end
    local ok, rows = pcall(MySQL.query.await,
        "SELECT id, name, active, end_date FROM vintage_seasons ORDER BY id DESC")
    if not ok or not rows then return {} end
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = {
            id      = r.id,
            name    = r.name,
            active  = (r.active == 1),
            endDate = r.end_date,
        }
    end
    return out
end

-- Resultado de una partida para un jugador
function DB.AddResult(identifier, name, mode, won, kills, deaths, xp)
    if not Available() then return end

    pcall(MySQL.update.await, [[
        INSERT INTO vintage_players (identifier, name, xp, wins, losses, kills, deaths, matches_played)
        VALUES (?, ?, ?, ?, ?, ?, ?, 1)
        ON DUPLICATE KEY UPDATE
            name = VALUES(name),
            xp = xp + VALUES(xp),
            wins = wins + VALUES(wins),
            losses = losses + VALUES(losses),
            kills = kills + VALUES(kills),
            deaths = deaths + VALUES(deaths),
            matches_played = matches_played + 1
    ]], { identifier, name, xp, won and 1 or 0, won and 0 or 1, kills, deaths })

    pcall(MySQL.update.await, [[
        INSERT INTO vintage_player_stats (identifier, mode, wins, losses, kills, deaths, matches)
        VALUES (?, ?, ?, ?, ?, ?, 1)
        ON DUPLICATE KEY UPDATE
            wins = wins + VALUES(wins),
            losses = losses + VALUES(losses),
            kills = kills + VALUES(kills),
            deaths = deaths + VALUES(deaths),
            matches = matches + 1
    ]], { identifier, mode, won and 1 or 0, won and 0 or 1, kills, deaths })

    local seasonId = DB.GetActiveSeasonId()
    if seasonId then
        pcall(MySQL.update.await, [[
            INSERT INTO vintage_season_stats (identifier, season_id, mode, wins, losses, kills, deaths, matches)
            VALUES (?, ?, ?, ?, ?, ?, ?, 1)
            ON DUPLICATE KEY UPDATE
                wins = wins + VALUES(wins),
                losses = losses + VALUES(losses),
                kills = kills + VALUES(kills),
                deaths = deaths + VALUES(deaths),
                matches = matches + 1
        ]], { identifier, seasonId, mode, won and 1 or 0, won and 0 or 1, kills, deaths })
    end
end

-- Histórico de partidas
function DB.SaveMatch(match, winner)
    if not Available() then return end
    local ok, id = pcall(MySQL.insert.await,
        "INSERT INTO vintage_matches (mode, map_name, weapon, rounds, winner, duration) VALUES (?, ?, ?, ?, ?, ?)",
        { match.mode, match.map, match.weapon, match.rounds, winner, os.time() - match.createdAt })
    if not ok or not id then return end
    for _, st in pairs(match.players) do
        pcall(MySQL.insert.await,
            "INSERT INTO vintage_match_players (match_id, identifier, name, team, kills, deaths, winner) VALUES (?, ?, ?, ?, ?, ?, ?)",
            { id, st.identifier, st.name, st.team, st.kills, st.deaths, (st.team == winner) and 1 or 0 })
    end
end

-- Ranking (las filas se ordenan y enumeran en server/matches.lua)
function DB.GetRanking(mode, seasonId, limit)
    if not Available() then return {} end

    local sql, params
    if mode == "general" and not seasonId then
        sql = [[
            SELECT p.identifier, p.name, p.discord_avatar AS avatar, p.xp, p.wins, p.losses, p.kills, p.deaths
            FROM vintage_players p
            ORDER BY p.xp DESC, p.wins DESC, p.kills DESC
            LIMIT ?
        ]]
        params = { limit }
    elseif mode == "general" then
        sql = [[
            SELECT p.identifier, p.name, p.discord_avatar AS avatar,
                   SUM(s.wins) AS wins, SUM(s.losses) AS losses,
                   SUM(s.kills) AS kills, SUM(s.deaths) AS deaths,
                   (SUM(s.wins) * ? + SUM(s.kills) * ?) AS xp
            FROM vintage_season_stats s
            JOIN vintage_players p ON p.identifier = s.identifier
            WHERE s.season_id = ?
            GROUP BY s.identifier
            ORDER BY xp DESC, wins DESC, kills DESC
            LIMIT ?
        ]]
        params = { Config.XP.win, Config.XP.kill, seasonId, limit }
    elseif seasonId then
        sql = [[
            SELECT p.identifier, p.name, p.discord_avatar AS avatar,
                   s.wins, s.losses, s.kills, s.deaths,
                   (s.wins * ? + s.kills * ?) AS xp
            FROM vintage_season_stats s
            JOIN vintage_players p ON p.identifier = s.identifier
            WHERE s.season_id = ? AND s.mode = ?
            ORDER BY s.wins DESC, s.kills DESC
            LIMIT ?
        ]]
        params = { Config.XP.win, Config.XP.kill, seasonId, mode, limit }
    else
        sql = [[
            SELECT p.identifier, p.name, p.discord_avatar AS avatar,
                   s.wins, s.losses, s.kills, s.deaths,
                   (s.wins * ? + s.kills * ?) AS xp
            FROM vintage_player_stats s
            JOIN vintage_players p ON p.identifier = s.identifier
            WHERE s.mode = ?
            ORDER BY s.wins DESC, s.kills DESC
            LIMIT ?
        ]]
        params = { Config.XP.win, Config.XP.kill, mode, limit }
    end

    local ok, rows = pcall(MySQL.query.await, sql, params)
    if ok and rows then return rows end
    return {}
end
