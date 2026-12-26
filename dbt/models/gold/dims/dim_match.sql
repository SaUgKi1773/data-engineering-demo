{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key=['match_id', '_source'],
        merge_update_columns=['match_round_type', 'match_round_number', 'match_round_name', 'match_type', 'match_name', 'match_short_name', 'match_result', 'kick_off_time', 'match_status'],
        post_hook=[
            "DELETE FROM {{ this }} WHERE match_sk IN (-1, -2)",
            "INSERT INTO {{ this }} SELECT * FROM (VALUES (-1, NULL::INTEGER, 'Unknown Match Round Type', NULL::INTEGER, 'Unknown Match Round Name', 'Unknown Match Type', 'Unknown Match', 'Unknown Match', 'Unknown Match Result', 'Unknown', 'Unknown Match Status', NULL::VARCHAR), (-2, NULL::INTEGER, 'Not Applicable Match Round Type', NULL::INTEGER, 'Not Applicable Match Round Name', 'Not Applicable Match Type', 'Not Applicable Match', 'Not Applicable Match', 'Not Applicable Match Result', 'Not Applicable', 'Not Applicable Match Status', NULL::VARCHAR)) t(match_sk, match_id, match_round_type, match_round_number, match_round_name, match_type, match_name, match_short_name, match_result, kick_off_time, match_status, _source)"
        ]
    )
}}

WITH regular_season_max AS (
    SELECT
        f.season_id,
        MAX(TRY_CAST(f.round_name AS INTEGER)) AS max_round
    FROM {{ ref('fixtures') }} f
    JOIN {{ ref('stages') }} sg ON sg.id = f.stage_id
    WHERE sg.name = 'Regular Season'
      AND TRY_CAST(f.round_name AS INTEGER) IS NOT NULL
    GROUP BY f.season_id
),
participants_pivot AS (
    SELECT
        fixture_id,
        MAX(CASE WHEN location = 'home' THEN team_id        END) AS home_team_id,
        MAX(CASE WHEN location = 'home' THEN team_name       END) AS home_team_name,
        MAX(CASE WHEN location = 'home' THEN team_short_code END) AS home_team_code,
        MAX(CASE WHEN location = 'away' THEN team_id        END) AS away_team_id,
        MAX(CASE WHEN location = 'away' THEN team_name       END) AS away_team_name,
        MAX(CASE WHEN location = 'away' THEN team_short_code END) AS away_team_code
    FROM {{ ref('fixture_participants') }}
    GROUP BY fixture_id
),
name_map AS (
    SELECT team_id, display_name, team_short_name AS short_name
    FROM {{ ref('team_names') }}
),
scores_pivot AS (
    SELECT
        fixture_id,
        MAX(CASE WHEN description = 'CURRENT' AND side = 'home' THEN goals END) AS goals_home,
        MAX(CASE WHEN description = 'CURRENT' AND side = 'away' THEN goals END) AS goals_away
    FROM {{ ref('fixture_scores') }}
    GROUP BY fixture_id
),
src AS (
    SELECT
        f.id                                                                     AS match_id,
        f._source                                                                AS _source,
        -- Conformed round type: one vocabulary across leagues.
        -- Scottish Premiership (501) models its post-split phase as fixture
        -- GROUPS (stage '2nd Phase' + groups 'Championship Group'/'Relegation
        -- Group') and names its pre-split stage inconsistently across seasons
        -- ('Regular Season' in 2025/26, '1st Phase' in 2026/27); map both onto
        -- the round types the Danish stage names already carry.
        {{ conformed_round_type('f.league_id', 'sg.name', 'f.group_name', 'f.round_name') }}
                                                                                 AS match_round_type,
        CASE
            -- Highlightly carries the number inside the label ("Apertura - 14");
            -- knockout rounds have none and stay NULL.
            WHEN f._source = 'highlightly'
                THEN TRY_CAST(regexp_extract(f.round_name, ' - ([0-9]+)$', 1) AS INTEGER)
            WHEN sg.name != 'Regular Season'
                 AND TRY_CAST(f.round_name AS INTEGER) IS NOT NULL
                 AND TRY_CAST(f.round_name AS INTEGER) <= rsm.max_round
            THEN TRY_CAST(f.round_name AS INTEGER) + rsm.max_round
            ELSE TRY_CAST(f.round_name AS INTEGER)
        END                                                                      AS match_round_number,
        -- match_type is the POINTS-BEARING distinction, not a description of
        -- the format: 'Regular League' puts points on the table, 'Knockout'
        -- does not. The two happen to coincide with format for every league we
        -- hold, but do not infer format from the label — a league running its
        -- title play-off as a round-robin would still be 'Knockout' here.
        CASE
            WHEN {{ awards_league_points('f.league_id', 'sg.type_developer_name', 'sg.name',
                                        'f.group_name', 'f.round_name') }}
            THEN 'Regular League'
            ELSE 'Knockout'
        END                                                                      AS match_type,
        COALESCE(nm_h.display_name, pp.home_team_name, '') || ' - ' || COALESCE(nm_a.display_name, pp.away_team_name, '') AS match_name,
        COALESCE(nm_h.short_name, pp.home_team_code, pp.home_team_name, '')
            || ' - ' || COALESCE(nm_a.short_name, pp.away_team_code, pp.away_team_name, '')      AS match_short_name,
        CASE WHEN {{ is_match_finished('f._source', 'f.state_developer_name', 'f.state_name',
                                       'sp.goals_home IS NOT NULL') }}
             THEN sp.goals_home::VARCHAR || ' - ' || sp.goals_away::VARCHAR
        END                                                                      AS match_result,
        -- Kick-off in the league's local time
        lpad(EXTRACT(hour   FROM (f.starting_at::TIMESTAMP AT TIME ZONE 'UTC')
             AT TIME ZONE {{ league_local_tz('f.league_id') }})::VARCHAR, 2, '0')
            || ':'
            || lpad(EXTRACT(minute FROM (f.starting_at::TIMESTAMP AT TIME ZONE 'UTC')
             AT TIME ZONE {{ league_local_tz('f.league_id') }})::VARCHAR, 2, '0')
                                                                                 AS kick_off_time,
        f.state_name                                                             AS match_status
    FROM {{ ref('fixtures') }} f
    -- LEFT, not INNER: Highlightly has no stage entity, so an inner join would
    -- drop its fixtures before the scope macro ever judged them.
    LEFT JOIN {{ ref('stages') }}      sg  ON sg.id          = f.stage_id
    LEFT JOIN regular_season_max       rsm ON rsm.season_id  = f.season_id
    LEFT JOIN participants_pivot       pp  ON pp.fixture_id  = f.id
    LEFT JOIN scores_pivot             sp  ON sp.fixture_id  = f.id
    LEFT JOIN name_map                 nm_h ON nm_h.team_id = pp.home_team_id
    LEFT JOIN name_map                 nm_a ON nm_a.team_id = pp.away_team_id
    -- League matches only; what counts varies by league (see the macro)
    WHERE {{ is_league_match('f.league_id', 'sg.type_developer_name', 'f.round_name') }}
)
SELECT
    {% if is_incremental() %}
    (SELECT COALESCE(MAX(match_sk), 0) FROM {{ this }} WHERE match_sk > 0)
        + ROW_NUMBER() OVER (ORDER BY match_id, _source) AS match_sk,
    {% else %}
    ROW_NUMBER() OVER (ORDER BY match_id, _source) AS match_sk,
    {% endif %}
    match_id,
    match_round_type,
    match_round_number,
    -- A round without a number is named by its round alone. Concatenating
    -- unconditionally collapsed the whole label to NULL for every knockout
    -- fixture, which is every Liga MX liguilla match.
    CASE
        WHEN match_round_number IS NULL THEN match_round_type
        ELSE match_round_type || ' - ' || match_round_number::VARCHAR
    END                                                     AS match_round_name,
    match_type,
    match_name,
    match_short_name,
    match_result,
    kick_off_time,
    match_status,
    _source
FROM src
