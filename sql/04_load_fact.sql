USE nhs_prescribing;
GO

-- =====================================================
-- 04_LOAD_FACT.SQL
-- Pipeline step 5: check the staging data, then load the fact table.
-- INNER JOINs silently drop rows that match no dimension,
-- so the orphan checks run before the insert.
-- =====================================================

-- Check 1: staging practice codes with no match in dim_practice (expect 0 rows)

SELECT s.practice_code
FROM stg_epd_raw AS s
LEFT JOIN dim_practice AS p
    ON s.practice_code = p.practice_code
WHERE p.practice_code IS NULL;

-- Check 2: staging presentation codes with no match in dim_drug (expect 0 rows)
SELECT s.BNF_PRESENTATION_CODE
FROM stg_epd_raw AS s
LEFT JOIN dim_drug AS d
    ON d.PRESENTATION_CODE = s.BNF_PRESENTATION_CODE
WHERE d.PRESENTATION_CODE IS NULL;


-- Audit: find staging rows that will fail conversion into fact_prescriptions types

SELECT 'QUANTITY' AS failing_column, *
FROM stg_epd_raw
WHERE TRY_CONVERT(INT, QUANTITY) IS NULL

UNION ALL

SELECT 'ITEMS', *
FROM stg_epd_raw
WHERE TRY_CONVERT(INT, ITEMS) IS NULL

UNION ALL

SELECT 'TOTAL_QUANTITY', *
FROM stg_epd_raw
WHERE TRY_CONVERT(INT, TOTAL_QUANTITY) IS NULL

UNION ALL

SELECT 'ADQ_USAGE', *
FROM stg_epd_raw
WHERE TRY_CONVERT(DECIMAL(10,2), ADQ_USAGE) IS NULL

UNION ALL

SELECT 'NIC', *
FROM stg_epd_raw
WHERE TRY_CONVERT(DECIMAL(10,2), NIC) IS NULL

UNION ALL

SELECT 'ACTUAL_COST', *
FROM stg_epd_raw
WHERE TRY_CONVERT(DECIMAL(12,4), ACTUAL_COST) IS NULL

UNION ALL

SELECT 'SNOMED_CODE', *
FROM stg_epd_raw
WHERE TRY_CONVERT(BIGINT, SNOMED_CODE) IS NULL

UNION ALL

SELECT 'UNIDENTIFIED', *
FROM stg_epd_raw
WHERE UNIDENTIFIED NOT IN ('Y', 'N');


INSERT INTO fact_prescriptions(date_key, practice_code, presentation_code, quantity, items,
total_quantity, adq_usage, nic, actual_cost, snomed_code, unidentified_flag)
SELECT DISTINCT 
	dd.DATE_KEY,
	s.PRACTICE_CODE,
	s.BNF_PRESENTATION_CODE,
	CAST(s.QUANTITY AS INT)                  AS quantity,
	CAST(s.ITEMS AS INT)                     AS items,
	CAST(s.TOTAL_QUANTITY AS INT)            AS total_quantity,
	CAST(s.ADQ_USAGE AS DECIMAL(10,2))       AS adq_usage,
	CAST(s.NIC AS DECIMAL(10,2))             AS nic,
	CAST(s.ACTUAL_COST AS DECIMAL(12,4))     AS actual_cost,
	CAST(s.SNOMED_CODE AS BIGINT)            AS snomed_code,
	s.UNIDENTIFIED                            AS unidentified_flag
FROM stg_epd_raw s
INNER JOIN dim_date dd
	ON dd.YEAR_MONTH = s.YEAR_MONTH
INNER JOIN dim_drug dr
	ON dr.PRESENTATION_CODE = s.BNF_PRESENTATION_CODE
INNER JOIN dim_practice dp
	ON s.practice_code = dp.practice_code;

-- Verify row count matches expectation (should be close to/equal to 97,998,
-- since fact grain = staging grain here - one row per prescription line)
SELECT COUNT(*) FROM fact_prescriptions;
