-- Grain: one row per player per club per season, players with a goal only.
-- Own goals count for nobody. Keyed on player_sk, as names are not unique.
SELECT * FROM (
    SELECT
        l.league_name,
        LEFT(CASE l.league_id
            WHEN 271    THEN d.season_denmark
            WHEN 501    THEN d.season_scotland
            WHEN 8      THEN d.season_england
            WHEN 82     THEN d.season_germany
            WHEN 68013  THEN d.season_germany_2
            WHEN 119924 THEN d.season_spain
            WHEN 173537 THEN d.season_turkey
            WHEN 223746 THEN d.season_mexico
        END, 7) AS season,
        e.player_sk,
        p.player_name                                                AS player,
        t.team_name                                                  AS club,
        COUNT(*)::DOUBLE                                             AS goals
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_league           l  ON l.league_sk            = e.league_sk
    JOIN superligaen.gold.dim_date             d  ON d.date_sk              = e.date_sk
    JOIN superligaen.gold.dim_match            m  ON m.match_sk             = e.match_sk
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    JOIN superligaen.gold.dim_player           p  ON p.player_sk            = e.player_sk
    JOIN superligaen.gold.dim_team             t  ON t.team_sk              = e.team_sk
    WHERE m.match_type = 'Regular League'
      AND et.event_group = 'Goal'
      AND et.event_type_name <> 'Own Goal'
      AND p.player_id IS NOT NULL
    GROUP BY 1, 2, 3, 4, 5
)
WHERE season >= '2020/21'
ORDER BY 1, 2, 3
