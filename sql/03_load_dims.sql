USE nhs_prescribing;
GO

-- =====================================================
-- 03_LOAD_DIMS.SQL
-- Pipeline step 4: populate the three dimensions from staging.
-- Pattern for every dim: INSERT INTO ... SELECT DISTINCT from stg_epd_raw,
-- with TRY_CAST doing type conversions. The dims' strict datatypes and
-- PKs act as the quality gate. Dims load before the fact (parents first).
-- =====================================================

-- -----------------------------------------------------
-- DIM_DATE
-- Source holds one month ('2026-04') repeated 97,998 times;
-- DISTINCT collapses it to a single row. Four of five columns
-- are derived from the YEAR_MONTH text using string functions.
-- -----------------------------------------------------

INSERT INTO dim_date (date_key, year_month, [year], month_number, month_name)
SELECT DISTINCT
    TRY_CAST(REPLACE(year_month, '-', '') AS INT) AS date_key,    -- '2026-04' -> '202604' -> INT (REPLACE runs first, then the cast)
    year_month,													  -- raw text kept as-is for display
    TRY_CAST(LEFT(year_month, 4) AS SMALLINT) AS [year],		  -- first 4 chars -> 2026
    TRY_CAST(RIGHT(year_month, 2) AS TINYINT) AS month_number,	-- last 2 chars -> 4 (leading zero lost in cast: correct, it's a number now)
    (CASE WHEN RIGHT(year_month, 2) = '04' THEN 'April' END) AS month_name		 -- TODO: replace with DATENAME on a constructed date when the 12-month API pull arrives
FROM stg_epd_raw;

-- Verify: expect exactly 1 row = 202604 | 2026-04 | 2026 | 4 | April
-- (Result 20-07-2026: passed)
SELECT * FROM dim_date;

-- -----------------------------------------------------
-- DIM_DRUG
-- One row per presentation (the PK). Five columns map directly
-- from the BNF_ staging columns; is_branded is derived - it exists
-- nowhere in the source.
-- -----------------------------------------------------

INSERT INTO dim_drug (presentation_code,presentation_name, chemical_substance_code,chemical_substance, bnf_chapter_code,is_branded)
SELECT DISTINCT 
	BNF_PRESENTATION_CODE,
	BNF_PRESENTATION_NAME,
	BNF_CHEMICAL_SUBSTANCE_CODE,
	BNF_CHEMICAL_SUBSTANCE,
	BNF_CHAPTER_PLUS_CODE,
	(CASE WHEN BNF_PRESENTATION_NAME LIKE 'Sertraline%' THEN 'N' ELSE 'Y' END) AS is_branded
	-- Derived flag: generic presentations are all named 'Sertraline...';
        -- anything else is a brand (Lustral, Contulen). Makes branded-vs-generic
        -- spend a one-click slice for business question 1.
FROM stg_epd_raw;

-- Verify 1: row count. Predicted 20-25; actual 16 (12 generic + 4 branded).
SELECT COUNT(*) FROM dim_drug;

-- Verify 2+3: content + flag correctness. ORDER BY puts the 'Y' rows on top
-- so branded products can be inspected in one glance.
-- (Result 20-07-2026: 4 branded - Contulen 50/100mg, Lustral 50/100mg - all correct)
SELECT presentation_code, presentation_name, is_branded
FROM dim_drug
ORDER BY is_branded DESC, presentation_name;

-- -----------------------------------------------------
-- DIM_PRACTICE
-- One row per practice (the PK). ~7,000 expected: EPD includes
-- GP surgeries plus OOH services, clinics, and UNIDENTIFIED buckets.
-- -----------------------------------------------------

-- PRE-LOAD CONSISTENCY CHECK - runs BEFORE the insert, on purpose.
-- DISTINCT removes exact copies but cannot fix disagreements: if one
-- practice_code appeared with two different spellings/postcodes, DISTINCT
-- would keep both rows and the PK would reject the load. This finds any
-- code with >1 distinct version of its nine columns.
-- (Result 20-07-2026: 0 rows - all consistent, load proven safe before running)

SELECT PRACTICE_CODE, COUNT(*) AS versions
FROM (
    SELECT DISTINCT PRACTICE_CODE, PRACTICE_NAME, POSTCODE,
                    PCO_CODE, PCO_NAME, ICB_CODE, ICB_NAME,
                    REGIONAL_OFFICE_CODE, REGIONAL_OFFICE_NAME
    FROM stg_epd_raw
) AS d
GROUP BY PRACTICE_CODE
HAVING COUNT(*) > 1;

INSERT INTO dim_practice(practice_code, practice_name, postcode, pco_code, pco_name, icb_code, icb_name, regional_office_code,  regional_office_name)
SELECT DISTINCT
	practice_code,
	 practice_name,
	 postcode,				-- the schema's only nullable column, by design: 198 staging
							-- rows lack postcodes and no business question uses them
	 pco_code,
	 pco_name,
	 icb_code,
	 icb_name,
	 regional_office_code,
	 regional_office_name
FROM stg_epd_raw;

-- Verify 1: count matches rows-affected. (Result: 7,032)
select COUNT(*) FROM dim_practice ;

-- Verify 2: content eyeball. Alphabetical TOP 5 surfaces the UNIDENTIFIED
-- bucket practices ('-' row and per-ICB 998-suffix codes) - present and
-- flagged, per the rows-stay-in policy.
select TOP 5 * FROM dim_practice;

-- Verify 3: NULL postcode count. 198 staging rows collapse to 38 distinct
-- practices without postcodes. (Result: 38)
SELECT COUNT(*) FROM dim_practice WHERE postcode IS NULL;
