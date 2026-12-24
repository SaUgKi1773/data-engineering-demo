{{ config(
    materialized='incremental',
    incremental_strategy='delete+insert',
    unique_key='fixture_id'
) }}

-- EAV table: one row per player per stat per fixture. Join with silver.types on type_id for metric name.
-- unique_key is a delete SCOPE for the same reason as fixture_lineups: details
-- hang off a lineup entry, so a reissued lineup brings new detail ids with it
-- and keying on the detail id would strand the superseded stats. Gold reads
-- these on (fixture_id, player_id), where a stranded row would hand minutes to
-- a player who never came on.
--
-- Pre-filter and project only the lineups array BEFORE unnesting, like
-- fixture_events: full raw_json carried through the unnest OOMs a history load.
WITH src AS MATERIALIZED (
    SELECT
        id,
        _ingested_at,
        json_transform(raw_json::VARCHAR, '{"lineups": ["JSON"]}').lineups AS lineups
    FROM {{ source('bronze', 'sportmonks__fixtures') }}
    WHERE json_array_length(json_extract(raw_json::VARCHAR, '$.lineups')) > 0
    {% if is_incremental() %}
      AND _ingested_at > (SELECT MAX(_ingested_at) FROM {{ this }})
    {% endif %}
),

lineups AS (
    SELECT
        f.id          AS fixture_id,
        f._ingested_at,
        lu            AS lineup_json
    FROM src AS f,
    unnest(f.lineups) AS t(lu)
    WHERE json_array_length(json_extract(lu::VARCHAR, '$.details')) > 0
)
SELECT
    (d->>'id')::BIGINT             AS id,
    lineups.fixture_id,
    (d->>'player_id')::INTEGER     AS player_id,
    (d->>'team_id')::INTEGER       AS team_id,
    (d->>'lineup_id')::BIGINT      AS lineup_id,
    (d->>'type_id')::INTEGER       AS type_id,
    TRY_CAST(
        CASE d->'data'->>'value'
            WHEN 'true'  THEN '1'
            WHEN 'false' THEN '0'
            ELSE d->'data'->>'value'
        END
    AS DOUBLE) AS value,
    lineups._ingested_at
FROM lineups,
unnest(json_transform(lineup_json::VARCHAR, '{"details": ["JSON"]}').details) AS t(d)
