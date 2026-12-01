-- Create the schema used for reusable reporting views.
CREATE SCHEMA IF NOT EXISTS project_reporting;


-- View 1: Summarize monthly trip demand, base fares, and driver earnings by borough and company.
CREATE OR REPLACE VIEW project_reporting.vw_monthly_trip_performance AS
SELECT
    d.year,
    d.month_num,
    d.month_name,
    z.borough,
    c.hvfhs_license_num,
    c.company_name,
    COUNT(*) AS total_trips,
    SUM(f.base_fare) AS total_base_fare,
    SUM(f.tips) AS total_tips,
    SUM(f.driver_pay) AS total_driver_pay,
    SUM(f.trip_miles) AS total_trip_miles,
    COUNT(*) FILTER (
        WHERE f.wait_min >= 0
    ) AS valid_wait_trips,
    SUM(f.wait_min) FILTER (
        WHERE f.wait_min >= 0
    ) AS total_valid_wait_min,
    ROUND(
        AVG(f.wait_min) FILTER (WHERE f.wait_min >= 0),
        2
    ) AS avg_wait_min
FROM project_dw.fact_trips AS f
JOIN project_dw.dim_date AS d
    ON d.date_key = f.date_key
JOIN project_dw.dim_zone AS z
    ON z.zone_key = f.pickup_zone_key
JOIN project_dw.dim_company AS c
    ON c.company_key = f.company_key
GROUP BY
    d.year,
    d.month_num,
    d.month_name,
    z.borough,
    c.hvfhs_license_num,
    c.company_name;


-- View 2: Compare hourly trip demand and valid customer waits across rain categories.
CREATE OR REPLACE VIEW project_reporting.vw_hourly_weather_performance AS
SELECT
    d.full_date,
    t.hour_of_day,
    t.peak_offpeak,
    w.rain_level,
    COUNT(*) AS total_trips,
    SUM(f.driver_pay) AS total_driver_pay,
    COUNT(*) FILTER (
        WHERE f.wait_min >= 0
    ) AS valid_wait_trips,
    SUM(f.wait_min) FILTER (
        WHERE f.wait_min >= 0
    ) AS total_valid_wait_min,
    ROUND(
        AVG(f.wait_min) FILTER (WHERE f.wait_min >= 0),
        2
    ) AS avg_wait_min
FROM project_dw.fact_trips AS f
JOIN project_dw.dim_date AS d
    ON d.date_key = f.date_key
JOIN project_dw.dim_timeofday AS t
    ON t.time_key = f.time_key
JOIN project_dw.dim_weather AS w
    ON w.weather_key = f.weather_key
GROUP BY
    d.full_date,
    t.hour_of_day,
    t.peak_offpeak,
    w.rain_level;


-- View 3: Compare zone trip demand with distinct mapped charging stations.
-- Aggregate each fact separately so coverage dates do not multiply trip counts.
-- Coverage represents the station inventory replicated by the current loader.
CREATE OR REPLACE VIEW project_reporting.vw_zone_charging_access AS
WITH zone_demand AS (
    SELECT
        pickup_zone_key AS zone_key,
        COUNT(*) AS total_trips
    FROM project_dw.fact_trips
    GROUP BY pickup_zone_key
),
zone_chargers AS (
    SELECT
        f.zone_key,
        COUNT(DISTINCT s.station_id) AS recorded_station_count
    FROM project_dw.fact_charger_coverage AS f
    JOIN project_dw.dim_station AS s
        ON s.station_key = f.station_key
    GROUP BY f.zone_key
)
SELECT
    z.zone_key,
    z.location_id,
    z.zone_name,
    z.borough,
    COALESCE(d.total_trips, 0) AS total_trips,
    COALESCE(c.recorded_station_count, 0) AS recorded_station_count,
    CASE
        WHEN COALESCE(c.recorded_station_count, 0) = 0
            THEN 'No recorded stations'
        WHEN c.recorded_station_count <= 2
            THEN '1-2 recorded stations'
        ELSE '3+ recorded stations'
    END AS coverage_band
FROM project_dw.dim_zone AS z
LEFT JOIN zone_demand AS d
    ON d.zone_key = z.zone_key
LEFT JOIN zone_chargers AS c
    ON c.zone_key = z.zone_key;


-- Verify that all three reporting views exist.
SELECT table_name AS view_name
FROM information_schema.views
WHERE table_schema = 'project_reporting'
  AND table_name IN (
      'vw_monthly_trip_performance',
      'vw_hourly_weather_performance',
      'vw_zone_charging_access'
  )
ORDER BY table_name;


-- Preview the monthly performance view.
SELECT *
FROM project_reporting.vw_monthly_trip_performance
ORDER BY year, month_num, borough, hvfhs_license_num
LIMIT 20;


-- Preview the hourly weather view.
SELECT *
FROM project_reporting.vw_hourly_weather_performance
ORDER BY full_date, hour_of_day, rain_level
LIMIT 20;


-- Preview the busiest NYC zones and their recorded station coverage.
SELECT *
FROM project_reporting.vw_zone_charging_access
WHERE borough IN (
    'Manhattan', 'Brooklyn', 'Queens', 'Bronx', 'Staten Island'
)
ORDER BY total_trips DESC, zone_key
LIMIT 20;


-- Check whether monthly reporting totals reconcile with the trip fact table.
SELECT
    (SELECT COUNT(*)
     FROM project_dw.fact_trips) AS fact_trip_count,

    (SELECT SUM(total_trips)
     FROM project_reporting.vw_monthly_trip_performance) AS view_trip_count,

    (SELECT SUM(driver_pay)
     FROM project_dw.fact_trips) AS fact_driver_pay,

    (SELECT SUM(total_driver_pay)
     FROM project_reporting.vw_monthly_trip_performance) AS view_driver_pay;