-- Grain: one row per league, season and quarter of an hour. Stoppage time
-- belongs to the period it extends.
SELECT * FROM (
    SELECT
        l.league_name,
        LEFT(CASE l.league_country
            WHEN 'Denmark'  THEN d.season_denmark
            WHEN 'Scotland' THEN d.season_scotland
            WHEN 'England'  THEN d.season_england
            WHEN 'Germany'  THEN d.season_germany
            WHEN 'Spain'    THEN d.season_spain
            WHEN 'Turkey'   THEN d.season_turkey
            WHEN 'Mexico'   THEN d.season_mexico
        END, 7) AS season,
        CASE mm.minute_bucket_sort
            WHEN 1 THEN '1-15'  WHEN 2 THEN '16-30' WHEN 3 THEN '31-45+' WHEN 4 THEN '31-45+'
            WHEN 5 THEN '46-60' WHEN 6 THEN '61-75' WHEN 7 THEN '76-90+' WHEN 8 THEN '76-90+'
        END                                                          AS period,
        COUNT(*)::DOUBLE                                             AS goals
    FROM superligaen.gold.fct_match_events          e
    JOIN superligaen.gold.dim_league           l  ON l.league_sk            = e.league_sk
    JOIN superligaen.gold.dim_date             d  ON d.date_sk              = e.date_sk
    JOIN superligaen.gold.dim_match            m  ON m.match_sk             = e.match_sk
    JOIN superligaen.gold.dim_match_event_type et ON et.match_event_type_sk = e.match_event_type_sk
    JOIN superligaen.gold.dim_match_minute     mm ON mm.match_minute_sk     = e.match_minute_sk
    WHERE m.match_type = 'Regular League'
      AND et.event_group = 'Goal'
      AND mm.minute_bucket_sort BETWEEN 1 AND 8
    GROUP BY 1, 2, 3
)
WHERE season >= '2020/21'
ORDER BY 1, 2, 3
