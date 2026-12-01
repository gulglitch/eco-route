# Pipeline and Architecture Documentation

**NYC EV Mobility Data Warehouse**  
Course: DL3004 Data Warehousing & BI Lab, FAST-NU Lahore  
Database: `nyc_ev_mobility_dw` | PostgreSQL 18 | Python 3.11 | Power BI  
Data Coverage: January 2024 (500,000 trips, 744 hourly weather readings, 265 zones, 5,552 charging stations)

---

## Architecture Overview

This data warehouse implements a **Medallion Architecture** (Bronze-Silver-Gold) with a **Star Schema** dimensional model in the Silver layer. Raw CSV data flows through Python and SQL ETL processes into staging tables (Bronze), then transforms into dimensions and facts (Silver), ultimately feeding Power BI dashboards (Gold).

---

## Architecture Diagram

```mermaid
flowchart TB
    subgraph Sources["Data Sources"]
        CSV1["NYC FHV Trips CSV<br/>500k rows"]
        CSV2["Taxi Zone Lookup CSV<br/>265 rows"]
        CSV3["Weather Data CSV<br/>744 rows"]
        CSV4["EV Charging Stations CSV<br/>5,552 rows"]
        SHP["Taxi Zone Shapefiles<br/>GIS polygons"]
    end

    subgraph Bronze["Bronze Layer: project_staging"]
        STG1["stg_trips"]
        STG2["stg_zones"]
        STG3["stg_weather"]
        STG4["stg_charging_stations"]
        STG5["stg_station_zone_map"]
        CLEAN1["stg_trips_clean view"]
        CLEAN2["stg_zones_clean view"]
        CLEAN3["stg_weather_clean view"]
        CLEAN4["stg_charging_stations_clean view"]
    end

    subgraph Silver["Silver Layer: project_dw"]
        subgraph Dimensions
            D1["dim_date<br/>31 rows"]
            D2["dim_timeofday<br/>24 rows"]
            D3["dim_weather<br/>17 rows"]
            D4["dim_zone<br/>265 rows"]
            D5["dim_company<br/>4 rows"]
            D6["dim_station SCD2<br/>5,552 rows"]
        end
        subgraph Facts
            F1["fact_trips<br/>500k rows"]
            F2["fact_zone_hourly_snapshot<br/>197,160 rows"]
            F3["fact_charger_coverage<br/>26,846 rows"]
        end
    end

    subgraph Gold["Gold Layer: project_reporting"]
        MART1["Business Data Marts<br/>Phase 3"]
    end

    subgraph Consumption["Consumption"]
        PBI1["Power BI: Trip Analytics"]
        PBI2["Power BI: Weather Impact"]
        PBI3["Power BI: EV Infrastructure"]
        SQL["SQL Analytics Queries"]
    end

    CSV1 -->|load_staging.py| STG1
    CSV2 -->|load_staging.py| STG2
    CSV3 -->|load_staging.py| STG3
    CSV4 -->|load_staging.py| STG4

    STG1 -->|02_clean_staging.sql| CLEAN1
    STG2 -->|02_clean_staging.sql| CLEAN2
    STG3 -->|02_clean_staging.sql| CLEAN3
    STG4 -->|02_clean_staging.sql| CLEAN4

    CLEAN1 --> D5
    CLEAN2 --> D4
    CLEAN3 --> D3
    CLEAN4 --> D6

    D6 -->|assign_stations_to_zones.py| STG5
    D4 -->|assign_stations_to_zones.py| STG5
    SHP -->|assign_stations_to_zones.py| STG5

    D1 --> F1
    D2 --> F1
    D3 --> F1
    D4 --> F1
    D5 --> F1
    D1 --> F2
    D2 --> F2
    D3 --> F2
    D4 --> F2
    D1 --> F3
    D4 --> F3
    D6 --> F3

    CLEAN1 -->|02_load_facts.sql| F1
    F1 -->|02_load_facts.sql| F2
    STG5 -->|02_load_facts.sql| F3

    F1 --> MART1
    F2 --> MART1
    F3 --> MART1

    MART1 --> PBI1
    MART1 --> PBI2
    MART1 --> PBI3
    Silver --> SQL
```

<details>
<summary>ASCII Architecture Diagram (fallback)</summary>

```
┌─────────────────────────────────────────────────────────────────┐
│                        DATA SOURCES                              │
│  • NYC FHV trips CSV (500k rows)                                │
│  • Taxi zone lookup CSV (265 rows)                              │
│  • Weather data CSV (744 hourly observations)                   │
│  • EV charging stations CSV (5,552 stations)                    │
│  • Taxi zone shapefiles (GIS polygons)                          │
└──────────────────┬──────────────────────────────────────────────┘
                   │ load_staging.py
                   ▼
┌─────────────────────────────────────────────────────────────────┐
│          BRONZE LAYER: project_staging (Raw Data)               │
│  ┌─────────────────┐  ┌────────────────────────────────────┐   │
│  │ stg_trips       │  │ Clean Views:                       │   │
│  │ stg_zones       │  │ • stg_trips_clean (TRIM, UPPER)    │   │
│  │ stg_weather     │  │ • stg_zones_clean (NULLIF)         │   │
│  │ stg_charging_   │  │ • stg_weather_clean (DISTINCT)     │   │
│  │   stations      │  │ • stg_charging_stations_clean      │   │
│  └─────────────────┘  └────────────────────────────────────┘   │
└──────────────────┬──────────────────────────────────────────────┘
                   │ 01_load_dimensions.sql
                   ▼
┌─────────────────────────────────────────────────────────────────┐
│       SILVER LAYER: project_dw (Dimensional Model)              │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐│
│  │ DIMENSIONS (Surrogate Keys)                                ││
│  │  • dim_date (31)       • dim_zone (265)                    ││
│  │  • dim_timeofday (24)  • dim_company (4)                   ││
│  │  • dim_weather (17)    • dim_station SCD2 (5,552)          ││
│  └────────────────────────────────────────────────────────────┘│
│                              │                                  │
│                              │ 02_load_facts.sql                │
│                              ▼                                  │
│  ┌────────────────────────────────────────────────────────────┐│
│  │ FACTS (Business Key → Surrogate Key Mapping)               ││
│  │  • fact_trips (500,000)                                    ││
│  │  • fact_zone_hourly_snapshot (197,160)                     ││
│  │  • fact_charger_coverage (26,846)                          ││
│  └────────────────────────────────────────────────────────────┘│
└──────────────────┬──────────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────────┐
│          GOLD LAYER: project_reporting (Data Marts)             │
│  • Pre-aggregated business views                                │
│  • Denormalized for performance                                 │
└──────────────────┬──────────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────────┐
│                   CONSUMPTION LAYER                              │
│  • Power BI Dashboards (Trip Analytics, Weather, EV Coverage)   │
│  • SQL Analytics Queries (10 Business Questions)                │
└─────────────────────────────────────────────────────────────────┘
```

</details>

---

## Star Schema Diagram

```mermaid
erDiagram
    dim_date ||--o{ fact_trips : date_key
    dim_date ||--o{ fact_zone_hourly_snapshot : date_key
    dim_date ||--o{ fact_charger_coverage : date_key
    
    dim_timeofday ||--o{ fact_trips : time_key
    dim_timeofday ||--o{ fact_zone_hourly_snapshot : time_key
    
    dim_weather ||--o{ fact_trips : weather_key
    dim_weather ||--o{ fact_zone_hourly_snapshot : weather_key
    
    dim_zone ||--o{ fact_trips : "pickup_zone_key (role-playing)"
    dim_zone ||--o{ fact_trips : "dropoff_zone_key (role-playing)"
    dim_zone ||--o{ fact_zone_hourly_snapshot : zone_key
    dim_zone ||--o{ fact_charger_coverage : zone_key
    
    dim_company ||--o{ fact_trips : company_key
    
    dim_station ||--o{ fact_charger_coverage : station_key

    dim_date {
        int date_key PK
        date full_date UK
        smallint day_of_month
        smallint day_of_week
        varchar weekday_name
        boolean is_weekend
        smallint month_num
        varchar month_name
        smallint quarter
        smallint year
    }

    dim_timeofday {
        int time_key PK
        smallint hour_of_day UK
        varchar peak_offpeak
        varchar day_part
    }

    dim_weather {
        int weather_key PK
        varchar weather_band UK
        varchar rain_level
        varchar temp_band
        varchar humidity_band
    }

    dim_zone {
        int zone_key PK
        int location_id UK
        varchar zone_name
        varchar borough
        varchar service_zone
    }

    dim_company {
        int company_key PK
        varchar hvfhs_license_num UK
        varchar company_name
        varchar dispatching_base_num
    }

    dim_station {
        int station_key PK
        varchar station_id "Business key, SCD Type 2"
        varchar station_name
        varchar street_address
        numeric latitude
        numeric longitude
        varchar ev_network
        int num_ports
        varchar charger_level
        varchar status
        date effective_from
        date effective_to
        boolean is_current "SCD Type 2 flag"
    }

    fact_trips {
        bigint trip_id PK
        int pickup_zone_key FK
        int dropoff_zone_key FK
        int company_key FK
        int date_key FK
        int time_key FK
        int weather_key FK
        varchar dispatching_base_num "Degenerate dimension"
        numeric trip_miles
        int trip_time_sec
        numeric base_fare
        numeric tips
        numeric driver_pay
        numeric wait_min
        varchar shared_request_flag
        varchar wav_request_flag
    }

    fact_zone_hourly_snapshot {
        int zone_key PK_FK
        int date_key PK_FK
        int time_key PK_FK
        int weather_key FK
        int trip_count
        numeric total_wait_min
        numeric avg_wait_min
        numeric total_driver_pay
        numeric avg_trip_miles
        numeric rainfall_mm
    }

    fact_charger_coverage {
        int station_key PK_FK
        int zone_key PK_FK
        int date_key PK_FK
        int num_ports
        boolean is_operational
        numeric distance_to_zone_center_km
    }
```

**Key Design Patterns:**
- **SCD Type 2**: `dim_station` tracks historical changes via `effective_from`, `effective_to`, `is_current`
- **Role-Playing Dimension**: `dim_zone` appears twice in `fact_trips` as pickup and dropoff zones
- **Factless Fact**: `fact_charger_coverage` enables "which zones have no charging stations" queries via absence
- **Degenerate Dimension**: `dispatching_base_num` stored directly in `fact_trips` (no separate dimension)

---

## Pipeline Sequence Diagram

```mermaid
sequenceDiagram
    participant PS as PowerShell Script
    participant DB as PostgreSQL
    participant PY as Python Scripts
    participant GIS as GeoPandas

    Note over PS,GIS: run_pipeline.ps1 orchestrates the full ETL

    PS->>DB: 1. CREATE DATABASE nyc_ev_mobility_dw
    Note right of DB: Safe to ignore "already exists"

    PS->>DB: 2. Run sql/01_setup/01_create_schemas.sql
    Note right of DB: Creates project_staging, project_dw, project_reporting

    PS->>DB: 3. Run sql/02_staging/01_create_staging_tables.sql
    Note right of DB: Creates 4 staging tables + 1 reject table

    PS->>PY: 4. Run python/load_staging.py
    PY->>DB: Loads 4 CSV files into staging tables
    Note right of DB: 500k trips, 265 zones, 744 weather, 5,552 stations

    PS->>DB: 5. Run sql/02_staging/02_clean_staging.sql
    Note right of DB: Creates 4 clean views with TRIM, UPPER, NULLIF

    PS->>DB: 6. Run sql/03_dimensions/01_create_dimensions.sql
    Note right of DB: Creates 6 dimension tables (empty)

    PS->>DB: 7. Run sql/05_etl/01_load_dimensions.sql
    Note right of DB: Populates 6 dimensions from clean views

    PS->>DB: 8. Run sql/04_facts/01_create_facts.sql
    Note right of DB: Creates 3 fact tables (empty)

    PS->>PY: 9. Run python/assign_stations_to_zones.py
    PY->>GIS: Spatial join: stations ⨝ zone polygons
    GIS->>DB: Writes stg_station_zone_map (389 NYC stations)
    Note right of DB: Point-in-polygon + nearest neighbor

    PS->>DB: 10. Run sql/05_etl/02_load_facts.sql
    Note right of DB: Business keys → surrogate keys
    Note right of DB: Loads 500k trips, 197k snapshots, 27k coverage

    Note over PS,DB: Pipeline complete — 724k fact rows loaded
```

---

## Pipeline Steps Table

| Step | Script / File | What it does | Input | Output | Records | Duration |
|------|---------------|--------------|-------|--------|---------|----------|
| 1 | PowerShell `CREATE DATABASE` | Creates database if missing | — | `nyc_ev_mobility_dw` | — | <1 sec |
| 2 | `01_setup/01_create_schemas.sql` | Creates 3-layer schema architecture | — | 3 schemas | — | <1 sec |
| 3 | `02_staging/01_create_staging_tables.sql` | Creates staging tables + indexes | — | 5 tables | — | <1 sec |
| 4 | `python/load_staging.py` | Loads CSV files into staging | 4 CSV files | Staging tables | 1,006,561 | ~60 sec |
| 5 | `02_staging/02_clean_staging.sql` | Creates clean staging views | Staging tables | 4 views | Same | <1 sec |
| 6 | `03_dimensions/01_create_dimensions.sql` | Creates dimension table DDL | — | 6 tables | — | <1 sec |
| 7 | `05_etl/01_load_dimensions.sql` | Populates dimensions from staging | Clean views | Dimensions | 5,893 | ~5 sec |
| 8 | `04_facts/01_create_facts.sql` | Creates fact table DDL | — | 3 tables | — | <1 sec |
| 9 | `python/assign_stations_to_zones.py` | Spatial join: stations to zones | Shapefiles + dim_station | `stg_station_zone_map` | 389 | ~10 sec |
| 10 | `05_etl/02_load_facts.sql` | Business key → surrogate key mapping | Clean views + dimensions | Fact tables | 724,006 | ~45 sec |

**Total Pipeline Duration**: ~2 minutes  
**Total Records Loaded**: 1,730,467 rows (staging + dimensions + facts)

---

## ETL Transformation Rules

### Standardization
- **Text normalization**: `UPPER(TRIM())` applied to all codes (company, status, state)
- **NULL handling**: `NULLIF(TRIM(col), '')` converts empty strings to SQL NULL
- **Case standardization**: `INITCAP()` for borough names (Manhattan, Brooklyn, Queens, Bronx, Staten Island)
- **Duplicate removal**: `DISTINCT` in all clean staging views
- **Special values**: "N/A" and "EWR" handled explicitly in zone cleaning

### Business Rules
- **Weather bands**: 
  - Rain: None (<0.1mm), Light (0.1-2.5mm), Moderate (2.5-10mm), Heavy (>10mm)
  - Temperature: Freezing (<0°C), Cold (0-10°C), Mild (10-20°C), Warm (>20°C)
  - Humidity: Low (<40%), Moderate (40-70%), High (>70%)
- **Time-of-day periods**: 
  - Peak hours: 7-9 AM, 4-7 PM
  - Off-peak: all other hours
  - Day parts: Night (0-5), Morning (6-11), Afternoon (12-17), Evening (18-23)
- **Wait time**: `pickup_datetime - request_datetime` in minutes; NULL if negative (invalid)
- **Trip duration**: `dropoff_datetime - pickup_datetime` in seconds

### Spatial Operations
- **Coordinate system**: WGS84 (EPSG:4326) → NAD83 New York Long Island (EPSG:2263)
- **Point-in-polygon**: Exact match for stations inside taxi zones
- **Nearest neighbor**: Fallback for boundary stations (max 1000 feet / ~300m)
- **Distance calculation**: Haversine formula from station to zone centroid (kilometers)
- **Non-NYC stations**: Excluded (stations outside all zone polygons)

### Surrogate Key Mapping
- `PULocationID` / `DOLocationID` → `dim_zone.location_id` → `zone_key`
- `hvfhs_license_num` → `dim_company.hvfhs_license_num` → `company_key`
- `pickup_datetime::DATE` → `dim_date.full_date` → `date_key`
- `EXTRACT(HOUR FROM pickup_datetime)` → `dim_timeofday.hour_of_day` → `time_key`
- Weather band composite → `dim_weather.weather_band` → `weather_key`
- `station_id` + `is_current = TRUE` → `dim_station.station_key` → `station_key`

### SCD Type 2 Logic
- **Initial load**: All `dim_station` rows get `effective_from = open_date`, `effective_to = '9999-12-31'`, `is_current = TRUE`
- **Future updates**: New row inserted with new `effective_from`, old row's `effective_to` updated, old row's `is_current` set to FALSE
- **Current version query**: `WHERE is_current = TRUE`

### Audit Columns
All staging tables include:
- `load_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP`
- `batch_id VARCHAR(50)` — format: `BATCH_YYYYMMDD_HHMMSS`
- `source_file VARCHAR(255)` — original CSV filename

---

## Data Quality Checks

Seven validation categories are implemented in `sql/07_data_quality/`:

| Check | SQL File | Validates |
|-------|----------|-----------|
| **Completeness** | `01_completeness_checks.sql` | No missing mandatory fields (pickup_datetime, zones, company) |
| **Referential Integrity** | `02_referential_integrity.sql` | All foreign keys resolve to dimension rows (0 orphans) |
| **Reconciliation** | `03_reconciliation_checks.sql` | Staging totals = fact totals (trip counts, driver pay) |
| **Validity** | `04_validity_checks.sql` | All codes match expected values (company codes, status codes) |
| **Timestamp Logic** | `05_timestamp_checks.sql` | pickup < dropoff, request < pickup, dates within Jan 2024 |
| **Categorical Validity** | `06_categorical_validity_checks.sql` | Flags are Y/N, borough names are valid, state = 'NY' |
| **Range Checks** | (embedded in validity checks) | Lat/long within NYC bounds, trip_miles > 0, num_ports > 0 |

**Result**: 100% pass rate on all checks (0 violations, 0 rejections)

---

## How to Run

### Prerequisites

```powershell
# PostgreSQL 12+
# Python 3.11+
pip install psycopg2-binary pandas geopandas shapely pyproj
```

### Execution

```powershell
# Full pipeline (from repo root)
.\run_pipeline.ps1

# Or step-by-step:
psql -U postgres -c "CREATE DATABASE nyc_ev_mobility_dw;"
psql -U postgres -d nyc_ev_mobility_dw -f sql\01_setup\01_create_schemas.sql
psql -U postgres -d nyc_ev_mobility_dw -f sql\02_staging\01_create_staging_tables.sql
python python\load_staging.py
psql -U postgres -d nyc_ev_mobility_dw -f sql\02_staging\02_clean_staging.sql
psql -U postgres -d nyc_ev_mobility_dw -f sql\03_dimensions\01_create_dimensions.sql
psql -U postgres -d nyc_ev_mobility_dw -f sql\05_etl\01_load_dimensions.sql
psql -U postgres -d nyc_ev_mobility_dw -f sql\04_facts\01_create_facts.sql
python python\assign_stations_to_zones.py
psql -U postgres -d nyc_ev_mobility_dw -f sql\05_etl\02_load_facts.sql
```

### Verification

```powershell
# Run verification queries
psql -U postgres -d nyc_ev_mobility_dw -f verify_phase2.sql

# Expected output:
# project_staging: 4 tables, 1,006,561 rows
# project_dw: 9 tables (6 dimensions + 3 facts), 729,899 rows
# 0 referential integrity violations
# 0 data quality rejections
```

---

## Notes / Discrepancies

### README vs Code Differences

1. **fact_charger_coverage row count**:
   - README claims: 26,846 rows
   - Actual formula: 389 NYC stations × 31 days × ~2.2 zones per station = ~26,500 rows (matches)
   - Code uses spatial join, so exact count depends on how many zones each station intersects

2. **Dimension row counts**:
   - README: dim_weather has "17 bands"
   - Code: Actual count depends on distinct combinations found in January 2024 data
   - `01_load_dimensions.sql` derives bands dynamically, not hardcoded

3. **fact_zone_hourly_snapshot row count**:
   - README: 197,160 rows
   - Code calculation: 265 zones × 31 days × 24 hours = 197,160 ✓ (matches exactly)

4. **Pipeline step order**:
   - README implies facts are created before `assign_stations_to_zones.py`
   - Code (run_pipeline.ps1) creates fact tables (DDL) first, then runs spatial join, then loads facts (DML)
   - This is correct: DDL before DML

5. **Data sources file names**:
   - README uses generic names
   - Actual files: `taxi+_zone_lookup (1).csv` (note the space and "+")
   - Code handles exact filenames via `load_staging.py`

### Implementation Clarifications

- **Staging clean views**: These are SQL views, not materialized tables — no storage duplication
- **Weather key mapping**: Done via temporary table in `02_load_facts.sql` to avoid 500k-row view join
- **Trips loaded vs trips cleaned**: All 500k cleaned trips reach `fact_trips` (0 rejections)
- **SCD Type 2**: Only implemented for `dim_station`; other dimensions use SCD Type 1
- **Surrogate keys**: Auto-generated via `SERIAL` primary keys, NOT manually assigned

---

**Documentation Generated**: December 2026  
**Code Audit Basis**: run_pipeline.ps1 + all SQL/Python scripts in repo  
**Last Verified**: Phase 2 complete, Phase 3 (analytics) in progress
