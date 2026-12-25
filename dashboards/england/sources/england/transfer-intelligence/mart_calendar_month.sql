-- Year and Year-Month filter options, straight from the date dimension so every
-- month is listed whether or not it has transfers. Starts where the transfer log
-- starts and runs through next year, so an upcoming winter window can be picked.
SELECT DISTINCT
    year::VARCHAR AS year,
    year_month
FROM superligaen.gold.dim_date
WHERE date_sk > 0
  AND year BETWEEN 2020 AND year(current_date) + 1
