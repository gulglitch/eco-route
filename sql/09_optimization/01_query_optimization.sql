-- STEP 1: Inspect existing trip indexes before the optimization experiment.
SELECT
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'project_dw'
  AND tablename = 'fact_trips'
ORDER BY indexname;


-- STEP 2: Refresh statistics so both measurements use current table information.
ANALYZE project_dw.fact_trips;


-- STEP 3: Confirm the experiment date and pickup zone exist and contain trips.
SELECT
    d.full_date,
    z.location_id,
    z.zone_name,
    COUNT(*) AS matching_trips
FROM project_dw.fact_trips AS f
JOIN project_dw.dim_date AS d
    ON d.date_key = f.date_key
JOIN project_dw.dim_zone AS z
    ON z.zone_key = f.pickup_zone_key
WHERE d.full_date = DATE '2024-01-15'
  AND z.location_id = 230
GROUP BY d.full_date, z.location_id, z.zone_name;


-- STEP 4 — BEFORE: Measure the existing plan before adding the composite index.
-- Run twice and save the second plan as the baseline.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    f.date_key,
    f.pickup_zone_key,
    COUNT(*) AS total_trips,
    SUM(f.base_fare) AS total_base_fare,
    SUM(f.driver_pay) AS total_driver_pay
FROM project_dw.fact_trips AS f
WHERE f.date_key = (
    SELECT date_key
    FROM project_dw.dim_date
    WHERE full_date = DATE '2024-01-15'
)
AND f.pickup_zone_key = (
    SELECT zone_key
    FROM project_dw.dim_zone
    WHERE location_id = 230
)
GROUP BY f.date_key, f.pickup_zone_key;


-- STEP 5: Create an index supporting the date and pickup-zone filters together.
CREATE INDEX IF NOT EXISTS idx_phase3_trips_date_pickup
ON project_dw.fact_trips (date_key, pickup_zone_key);


-- STEP 6 — AFTER: Measure exactly the same query after creating the index.
-- Run twice and save the second plan for comparison.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    f.date_key,
    f.pickup_zone_key,
    COUNT(*) AS total_trips,
    SUM(f.base_fare) AS total_base_fare,
    SUM(f.driver_pay) AS total_driver_pay
FROM project_dw.fact_trips AS f
WHERE f.date_key = (
    SELECT date_key
    FROM project_dw.dim_date
    WHERE full_date = DATE '2024-01-15'
)
AND f.pickup_zone_key = (
    SELECT zone_key
    FROM project_dw.dim_zone
    WHERE location_id = 230
)
GROUP BY f.date_key, f.pickup_zone_key;


-- STEP 7: Check the index definition and its storage size.
SELECT
    indexname,
    indexdef,
    pg_size_pretty(
        pg_relation_size(
            to_regclass(format('%I.%I', schemaname, indexname))
        )
    ) AS index_size
FROM pg_indexes
WHERE schemaname = 'project_dw'
  AND tablename = 'fact_trips'
  AND indexname = 'idx_phase3_trips_date_pickup';