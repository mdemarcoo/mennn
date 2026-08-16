-- ============================================================
-- VINTAGE MATCHES — Configuración
-- Recurso compartido: server + client
-- ============================================================
Config = {}

-- Comandos
Config.OpenCommand  = "matches"   -- abre/cierra el menú
Config.LeaveCommand = "leave"     -- sale de la partida en curso

-- Spawn por defecto (fuera del matchmaking)
Config.DefaultSpawn = vector4(196.0, -932.0, 30.7, 0.0)

-- Routing buckets
Config.DefaultBucket = 0          -- bucket normal del servidor
Config.BucketStart   = 1001       -- primer bucket de partida

-- Modos de partida (maxPlayers debe ser par: la mitad por equipo)
Config.Modes = {
    ["1v1"] = { label = "1V1", desc = "DUELO INDIVIDUAL", maxPlayers = 2 },
    ["2v2"] = { label = "2V2", desc = "DUELO POR PAREJAS", maxPlayers = 4 },
    ["3v3"] = { label = "3V3", desc = "DUELO DE ESCUADRA", maxPlayers = 6 },
    ["4v4"] = { label = "4V4", desc = "GUERRA DE EQUIPOS", maxPlayers = 8 },
}

-- Rondas (best of X) y valor por defecto
Config.Rounds        = { 3, 5, 7, 9, 11 }
Config.DefaultRounds = 3

-- Armas disponibles en el matchmaking
Config.Weapons = {
    ["pistola"]  = { label = "PISTOL MK2",    weapon = "WEAPON_PISTOL_MK2",      ammo = 200, icon = "pistol" },
    ["carabina"] = { label = "CARBINE RIFLE", weapon = "WEAPON_CARBINERIFLE",    ammo = 240, icon = "rifle" },
    ["smg"]      = { label = "SMG MK2",       weapon = "WEAPON_SMG_MK2",         ammo = 200, icon = "smg" },
    ["escopeta"] = { label = "PUMP SHOTGUN",  weapon = "WEAPON_PUMPSHOTGUN",     ammo = 64,  icon = "shotgun" },
    ["sniper"]   = { label = "SNIPER MK2",    weapon = "WEAPON_SNIPERRIFLE_MK2", ammo = 40,  icon = "sniper" },
}

-- ============================================================
-- MAPAS
-- Coordenadas ORIENTATIVAS: ajústalas a tu servidor.
-- teams.A/B: 4 spawns cada uno (1V1 usa el 1º, 2V2 el 1º y 2º...).
-- lobby: zona de espera. endSpawn: spawn al terminar.
-- bounds: caja de límites del combate (min/max).
-- ============================================================
Config.Maps = {
    ["legion"] = {
        label = "Legion Plaza",
        teams = {
            A = {
                vector4(196.0, -915.0, 30.7, 90.0),
                vector4(182.0, -922.0, 30.7, 90.0),
                vector4(210.0, -908.0, 30.7, 90.0),
                vector4(168.0, -928.0, 30.7, 90.0),
            },
            B = {
                vector4(196.0, -950.0, 30.7, 270.0),
                vector4(210.0, -943.0, 30.7, 270.0),
                vector4(182.0, -957.0, 30.7, 270.0),
                vector4(224.0, -937.0, 30.7, 270.0),
            },
        },
        lobby    = vector4(196.0, -972.0, 30.7, 0.0),
        endSpawn = vector4(196.0, -932.0, 30.7, 0.0),
        bounds = { min = vector3(130.0, -990.0, 20.0), max = vector3(270.0, -880.0, 60.0) },
    },
    ["airfield"] = {
        label = "Sandy Airfield",
        teams = {
            A = {
                vector4(1720.0, 3295.0, 41.1, 180.0),
                vector4(1710.0, 3305.0, 41.1, 180.0),
                vector4(1730.0, 3285.0, 41.1, 180.0),
                vector4(1700.0, 3315.0, 41.1, 180.0),
            },
            B = {
                vector4(1780.0, 3295.0, 41.1, 0.0),
                vector4(1790.0, 3305.0, 41.1, 0.0),
                vector4(1770.0, 3285.0, 41.1, 0.0),
                vector4(1800.0, 3315.0, 41.1, 0.0),
            },
        },
        lobby    = vector4(1750.0, 3260.0, 41.1, 0.0),
        endSpawn = vector4(1750.0, 3240.0, 41.1, 0.0),
        bounds = { min = vector3(1640.0, 3220.0, 30.0), max = vector3(1860.0, 3400.0, 60.0) },
    },
    ["desierto"] = {
        label = "Desierto",
        teams = {
            A = {
                vector4(1700.0, 3880.0, 34.0, 180.0),
                vector4(1690.0, 3890.0, 34.0, 180.0),
                vector4(1710.0, 3870.0, 34.0, 180.0),
                vector4(1680.0, 3900.0, 34.0, 180.0),
            },
            B = {
                vector4(1760.0, 3880.0, 34.0, 0.0),
                vector4(1770.0, 3890.0, 34.0, 0.0),
                vector4(1750.0, 3870.0, 34.0, 0.0),
                vector4(1780.0, 3900.0, 34.0, 0.0),
            },
        },
        lobby    = vector4(1730.0, 3840.0, 34.0, 0.0),
        endSpawn = vector4(1730.0, 3820.0, 34.0, 0.0),
        bounds = { min = vector3(1620.0, 3800.0, 25.0), max = vector3(1850.0, 3960.0, 55.0) },
    },
}

-- Auto-balance: asigna al equipo con menos jugadores
Config.AutoBalanceTeams = true

-- Contraseña mínima para partidas privadas
Config.MinPasswordLength = 3

-- Countdown de ronda (3·2·1·¡YA!) y pausa entre rondas (segundos)
Config.CountdownSeconds = 3
Config.IntermissionTime = 5

-- Tiempo por ronda en segundos (0 = sin límite)
Config.MaxMatchTime = 300

-- Comportamiento al agotarse el tiempo:
--   alive_count  -> gana el equipo con más vivos
--   sudden_death -> se ignora el tiempo; gana la siguiente baja
--   draw         -> la ronda no otorga punto
Config.RoundTimeoutMode = "alive_count"

-- Vehículos dentro del matchmaking
Config.AllowVehicles = false

-- Límites del mapa de combate
Config.Bounds = {
    enabled      = true,
    mode         = "return", -- warn | return | eliminate
    warnInterval = 5,        -- segundos entre avisos (modo warn)
}

-- Identidad
Config.Identity = {
    fallbackName   = "Jugador",
    fallbackAvatar = "", -- si vacío: inicial con color automático
}

-- Discord (solo servidor; el token va como convar, NO aquí)
Config.Discord = {
    apiBase    = "https://discord.com/api/v10",
    cacheTime  = 86400, -- 24h
    avatarSize = 128,
}

-- XP
Config.XP = {
    win      = 100,
    loss     = 20,
    kill     = 10,
    perLevel = 300, -- XP necesaria por nivel (NVL. XX en la UI)
}

-- Logs en consola
Config.Logging = { enabled = true }

-- Temporada inicial (se siembra en BD si no hay ninguna activa)
Config.Season = { name = "Temporada 1" }

-- Límites
Config.Limits = {
    maxConcurrentMatches = 16, -- lobbies activos simultáneos
    lobbyTimeout         = 300, -- segundos sin jugadores hasta destruir el lobby
}

-- Administración
Config.Admin = {
    acePermission = "vintage.admin",
    identifiers   = {}, -- opcional: lista de identificadores con permisos
    commands = {
        list      = "matchlist",
        cancel    = "matchcancel",
        kick      = "matchkick",
        forceend  = "matchforceend",
        debug     = "matchdebug",
    },
}

-- Framework opcional (solo afecta al nombre mostrado)
--   auto        -> detecta ESX/QBCore si están cargados
--   esx | qbcore -> fuerza el adaptador
--   standalone  -> usa el nombre nativo de FiveM (Steam)
Config.Framework = { mode = "auto" }
