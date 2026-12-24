-- One row per league: what the platform tiles show. The two NULL-id sentinel
-- rows are left out.
SELECT
    league_id,
    league_name,
    league_logo,
    league_country,
    league_country_flag
FROM superligaen.gold.dim_league
WHERE league_id IS NOT NULL
ORDER BY league_id
