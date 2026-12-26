-- Grain: one row per club per season. Additive counts only.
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
        t.team_name                                                  AS club,
        COUNT(*)::DOUBLE                                             AS matches,
        (COUNT(*) FILTER (WHERE r.match_result = 'Win'))::DOUBLE     AS wins,
        (COUNT(*) FILTER (WHERE r.match_result = 'Draw'))::DOUBLE    AS draws,
        (COUNT(*) FILTER (WHERE r.match_result = 'Loss'))::DOUBLE    AS losses,
        SUM(f.goals_scored)::DOUBLE                                  AS goals_for,
        SUM(f.goals_conceded)::DOUBLE                                AS goals_against,
        SUM(f.points_earned)::DOUBLE                                 AS points
    FROM superligaen.gold.fct_team_matches      f
    JOIN superligaen.gold.dim_league       l ON l.league_sk       = f.league_sk
    JOIN superligaen.gold.dim_date         d ON d.date_sk         = f.date_sk
    JOIN superligaen.gold.dim_match        m ON m.match_sk        = f.match_sk
    JOIN superligaen.gold.dim_match_result r ON r.match_result_sk = f.match_result_sk
    JOIN superligaen.gold.dim_team         t ON t.team_sk         = f.team_sk
    WHERE m.match_type = 'Regular League'
      AND r.match_result IN ('Win', 'Draw', 'Loss')
    GROUP BY 1, 2, 3
)
WHERE season >= '2020/21'
ORDER BY 1, 2, 3
