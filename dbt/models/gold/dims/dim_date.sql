-- One row per calendar date. Season boundaries differ per country (and a
-- future league may even run calendar-year seasons), so each league in scope
-- gets its own season columns via its own range join — a date matches at most
-- one season per league, which guarantees uniqueness by construction.
--
-- `season` / `is_current_season` are the Danish columns under their original
-- names: the Superliga marts and the discussion generator query them, and
-- they predate multi-league support. Every other league's marts must use the
-- country-suffixed columns.
--
-- Like every other FK-referenced dimension, this one carries the -1 (Unknown)
-- and -2 (Not Applicable) sentinels. Without them a fact row with an unknown
-- date points at nothing and is silently dropped by any inner join to this
-- table: 725 transfers with no recorded date were invisible across every site
-- until these rows existed.
WITH season_ranges AS (
    SELECT
        league_id,
        name          AS season,
        starting_at::DATE AS season_start,
        ending_at::DATE   AS season_end,
        is_current
    FROM {{ ref('seasons') }}
),
calendar AS (
SELECT
    (year(d) * 10000 + month(d) * 100 + day(d))::INTEGER AS date_sk,
    d::DATE                                               AS date,
    year(d)::INTEGER                                      AS year,
    'Q' || quarter(d)::INTEGER                            AS quarter,
    month(d)::INTEGER                                     AS month,
    monthname(d)                                          AS month_name,
    strftime(d, '%Y-%m')                                  AS year_month,
    weekofyear(d)::INTEGER                                AS week_number,
    isodow(d)::INTEGER                                    AS day_of_week,
    dayname(d)                                            AS day_name,
    CASE WHEN isodow(d) IN (6, 7) THEN 'Weekend' ELSE 'Weekday' END AS is_weekend,
    LEFT(dk.season, 4) || '/' || RIGHT(dk.season, 2)      AS season,
    COALESCE(dk.is_current, false)                        AS is_current_season,
    LEFT(dk.season, 4) || '/' || RIGHT(dk.season, 2)      AS season_denmark,
    COALESCE(dk.is_current, false)                        AS is_current_season_denmark,
    LEFT(sco.season, 4) || '/' || RIGHT(sco.season, 2)    AS season_scotland,
    COALESCE(sco.is_current, false)                       AS is_current_season_scotland,
    -- The Highlightly leagues' season names arrive display-ready from silver
    -- (derived from match dates), so unlike the Sportmonks '2025/2026' they
    -- need no reformatting here. Mexico's carry the tournament, because
    -- Apertura and Clausura are separate competitions with their own tables
    -- and champions: '2025/26 - Apertura', '2025/26 - Clausura'.
    esp.season                                            AS season_spain,
    COALESCE(esp.is_current, false)                       AS is_current_season_spain,
    mex.season                                            AS season_mexico,
    COALESCE(mex.is_current, false)                       AS is_current_season_mexico,
    tur.season                                            AS season_turkey,
    COALESCE(tur.is_current, false)                       AS is_current_season_turkey,
    LEFT(eng.season, 4) || '/' || RIGHT(eng.season, 2)    AS season_england,
    COALESCE(eng.is_current, false)                       AS is_current_season_england,
    LEFT(ger.season, 4) || '/' || RIGHT(ger.season, 2)    AS season_germany,
    COALESCE(ger.is_current, false)                       AS is_current_season_germany,
    -- A second league in the same country gets its own columns too: it starts
    -- weeks before the Bundesliga.
    ger2.season                                           AS season_germany_2,
    COALESCE(ger2.is_current, false)                      AS is_current_season_germany_2
FROM generate_series(DATE '2010-01-01', DATE '2030-12-31', INTERVAL '1 day') t(d)
LEFT JOIN season_ranges dk  ON d::DATE BETWEEN dk.season_start  AND dk.season_end  AND dk.league_id  = 271
LEFT JOIN season_ranges sco ON d::DATE BETWEEN sco.season_start AND sco.season_end AND sco.league_id = 501
LEFT JOIN season_ranges esp ON d::DATE BETWEEN esp.season_start AND esp.season_end AND esp.league_id = 119924
LEFT JOIN season_ranges mex ON d::DATE BETWEEN mex.season_start AND mex.season_end AND mex.league_id = 223746
LEFT JOIN season_ranges tur ON d::DATE BETWEEN tur.season_start AND tur.season_end AND tur.league_id = 173537
LEFT JOIN season_ranges eng ON d::DATE BETWEEN eng.season_start AND eng.season_end AND eng.league_id = 8
LEFT JOIN season_ranges ger ON d::DATE BETWEEN ger.season_start AND ger.season_end AND ger.league_id = 82
LEFT JOIN season_ranges ger2 ON d::DATE BETWEEN ger2.season_start AND ger2.season_end AND ger2.league_id = 68013
)
SELECT * FROM calendar
UNION ALL
SELECT * FROM (VALUES
    (-1, NULL::DATE, NULL::INTEGER, 'Unknown Quarter', NULL::INTEGER, 'Unknown Month', 'Unknown Year Month',
     NULL::INTEGER, NULL::INTEGER, 'Unknown Day', 'Unknown Day Type',
     'Unknown Season', false, 'Unknown Season', false, 'Unknown Season', false,
     'Unknown Season', false, 'Unknown Season', false, 'Unknown Season', false,
     'Unknown Season', false, 'Unknown Season', false, 'Unknown Season', false),
    (-2, NULL::DATE, NULL::INTEGER, 'Not Applicable Quarter', NULL::INTEGER, 'Not Applicable Month', 'Not Applicable Year Month',
     NULL::INTEGER, NULL::INTEGER, 'Not Applicable Day', 'Not Applicable Day Type',
     'Not Applicable Season', false, 'Not Applicable Season', false, 'Not Applicable Season', false,
     'Not Applicable Season', false, 'Not Applicable Season', false, 'Not Applicable Season', false,
     'Not Applicable Season', false, 'Not Applicable Season', false, 'Not Applicable Season', false)
) s(date_sk, date, year, quarter, month, month_name, year_month, week_number, day_of_week, day_name,
    is_weekend, season, is_current_season, season_denmark, is_current_season_denmark,
    season_scotland, is_current_season_scotland,
    season_spain, is_current_season_spain, season_mexico, is_current_season_mexico,
    season_turkey, is_current_season_turkey, season_england, is_current_season_england,
    season_germany, is_current_season_germany, season_germany_2, is_current_season_germany_2)
