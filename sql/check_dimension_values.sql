-- =====================================================
-- Data Quality Fix & Dimension Value Verification
-- Purpose: Fix NaN borough + Check distinct categorical values
-- Database: nyc_ev_mobility_dw
-- =====================================================

-- ========================================
-- 1. FIX NaN BOROUGH ISSUE
-- ========================================

-- Check current borough values before fix
SELECT 
    borough,
    COUNT(*) AS zone_count
FROM project_dw.dim_zone
GROUP BY borough
ORDER BY zone_count DESC;

-- Update NaN/NULL boroughs to 'Unknown'
UPDATE project_dw.dim_zone 
SET borough = 'Unknown' 
WHERE borough IS NULL 
   OR LOWER(borough) = 'nan'
   OR TRIM(borough) = '';

-- Verify the fix
SELECT 
    borough,
    COUNT(*) AS zone_count
FROM project_dw.dim_zone
GROUP BY borough
ORDER BY zone_count DESC;

-- ========================================
-- 2. CHECK WEATHER DIMENSION VALUES
-- ========================================

SELECT 
    'dim_weather - rain_level' AS dimension_attribute,
    rain_level AS distinct_value,
    COUNT(*) AS record_count
FROM project_dw.dim_weather
GROUP BY rain_level
ORDER BY 
    CASE rain_level
        WHEN 'None' THEN 1
        WHEN 'Light Rain' THEN 2
        WHEN 'Moderate Rain' THEN 3
        WHEN 'Heavy Rain' THEN 4
        ELSE 5
    END;

-- ========================================
-- 3. CHECK TIME-OF-DAY DIMENSION VALUES
-- ========================================

-- Peak/Off-Peak values
SELECT 
    'dim_timeofday - peak_offpeak' AS dimension_attribute,
    peak_offpeak AS distinct_value,
    COUNT(*) AS hour_count
FROM project_dw.dim_timeofday
GROUP BY peak_offpeak
ORDER BY peak_offpeak;

-- Day Part values
SELECT 
    'dim_timeofday - day_part' AS dimension_attribute,
    day_part AS distinct_value,
    COUNT(*) AS hour_count
FROM project_dw.dim_timeofday
GROUP BY day_part
ORDER BY 
    CASE day_part
        WHEN 'Night' THEN 1
        WHEN 'Morning' THEN 2
        WHEN 'Afternoon' THEN 3
        WHEN 'Evening' THEN 4
        ELSE 5
    END;

-- Full time-of-day breakdown
SELECT 
    hour_of_day,
    peak_offpeak,
    day_part
FROM project_dw.dim_timeofday
ORDER BY hour_of_day;

-- ========================================
-- 4. CHECK STATION DIMENSION VALUES
-- ========================================

-- Charger Level values
SELECT 
    'dim_station - charger_level' AS dimension_attribute,
    charger_level AS distinct_value,
    COUNT(*) AS station_count
FROM project_dw.dim_station
WHERE is_current = TRUE
GROUP BY charger_level
ORDER BY station_count DESC;

-- ========================================
-- 5. ADDITIONAL USEFUL CHECKS
-- ========================================

-- Check company names
SELECT 
    'dim_company - company_name' AS dimension_attribute,
    company_name AS distinct_value,
    hvfhs_license_num AS license_code
FROM project_dw.dim_company
ORDER BY company_name;

-- Check weather band combinations
SELECT 
    weather_band,
    rain_level,
    temp_band,
    humidity_band,
    COUNT(*) AS combination_count
FROM project_dw.dim_weather
GROUP BY weather_band, rain_level, temp_band, humidity_band
ORDER BY rain_level, temp_band, humidity_band;

-- Check zone service types
SELECT 
    service_zone,
    COUNT(*) AS zone_count,
    COUNT(DISTINCT borough) AS borough_count
FROM project_dw.dim_zone
GROUP BY service_zone
ORDER BY zone_count DESC;

-- ========================================
-- 6. SUMMARY STATISTICS
-- ========================================

SELECT 
    'DIMENSION SUMMARY' AS summary_type,
    'Total Zones' AS metric,
    COUNT(*) AS value
FROM project_dw.dim_zone

UNION ALL

SELECT 
    'DIMENSION SUMMARY',
    'Total Weather Bands',
    COUNT(*)
FROM project_dw.dim_weather

UNION ALL

SELECT 
    'DIMENSION SUMMARY',
    'Total Hours',
    COUNT(*)
FROM project_dw.dim_timeofday

UNION ALL

SELECT 
    'DIMENSION SUMMARY',
    'Current Stations',
    COUNT(*)
FROM project_dw.dim_station
WHERE is_current = TRUE

UNION ALL

SELECT 
    'DIMENSION SUMMARY',
    'Total Companies',
    COUNT(*)
FROM project_dw.dim_company;

-- ========================================
-- END OF VERIFICATION SCRIPT
-- ========================================
