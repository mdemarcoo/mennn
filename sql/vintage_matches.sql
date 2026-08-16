-- ============================================================
-- VINTAGE MATCHES — Esquema de base de datos
-- El recurso crea estas tablas automáticamente al arrancar.
-- Importación manual opcional:
--   mysql -u root -p tu_base_de_datos < sql/vintage_matches.sql
-- ============================================================

CREATE TABLE IF NOT EXISTS vintage_players (
  identifier     VARCHAR(64)  NOT NULL PRIMARY KEY,
  name           VARCHAR(64)  NOT NULL DEFAULT 'Jugador',
  discord_id     VARCHAR(32)  DEFAULT NULL,
  discord_avatar VARCHAR(160) DEFAULT NULL,
  avatar_updated INT          NOT NULL DEFAULT 0,
  xp             INT          NOT NULL DEFAULT 0,
  wins           INT          NOT NULL DEFAULT 0,
  losses         INT          NOT NULL DEFAULT 0,
  kills          INT          NOT NULL DEFAULT 0,
  deaths         INT          NOT NULL DEFAULT 0,
  matches_played INT          NOT NULL DEFAULT 0,
  created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_vintage_players_xp (xp),
  KEY idx_vintage_players_wins (wins)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS vintage_player_stats (
  identifier VARCHAR(64) NOT NULL,
  mode       VARCHAR(8)  NOT NULL,
  wins       INT NOT NULL DEFAULT 0,
  losses     INT NOT NULL DEFAULT 0,
  kills      INT NOT NULL DEFAULT 0,
  deaths     INT NOT NULL DEFAULT 0,
  matches    INT NOT NULL DEFAULT 0,
  PRIMARY KEY (identifier, mode)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS vintage_seasons (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(64)  NOT NULL,
  start_date TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  end_date   TIMESTAMP    NULL DEFAULT NULL,
  active     TINYINT(1)   NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS vintage_season_stats (
  identifier VARCHAR(64) NOT NULL,
  season_id  INT UNSIGNED NOT NULL,
  mode       VARCHAR(8)  NOT NULL,
  wins       INT NOT NULL DEFAULT 0,
  losses     INT NOT NULL DEFAULT 0,
  kills      INT NOT NULL DEFAULT 0,
  deaths     INT NOT NULL DEFAULT 0,
  matches    INT NOT NULL DEFAULT 0,
  PRIMARY KEY (identifier, season_id, mode)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS vintage_matches (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  mode       VARCHAR(8)   NOT NULL,
  map_name   VARCHAR(64)  NOT NULL,
  weapon     VARCHAR(64)  NOT NULL,
  rounds     INT NOT NULL DEFAULT 3,
  winner     VARCHAR(4)   DEFAULT NULL,
  duration   INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ended_at   TIMESTAMP    NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS vintage_match_players (
  match_id   INT UNSIGNED NOT NULL,
  identifier VARCHAR(64)  NOT NULL,
  name       VARCHAR(64)  NOT NULL DEFAULT '',
  team       VARCHAR(4)   NOT NULL DEFAULT 'A',
  kills      INT NOT NULL DEFAULT 0,
  deaths     INT NOT NULL DEFAULT 0,
  winner     TINYINT(1)   NOT NULL DEFAULT 0,
  PRIMARY KEY (match_id, identifier),
  KEY idx_vintage_match_players_identifier (identifier)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
