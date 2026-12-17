USE nhs_prescribing;

GO

-- =====================================================
-- 02_LOAD_STAGING.SQL
-- Loads the raw EPD CSV (sertraline, April 2026) into staging
-- Pipeline step 3: land the data, verify it, before any transforms
-- =====================================================

-- Staging table: all 27 columns VARCHAR(255) on purpose -
-- no rows rejected at load time, every row lands and can be inspected.
-- Strict types + constraints apply later at the INSERT into final tables (the quality gate).

CREATE TABLE stg_epd_raw(
YEAR_MONTH VARCHAR(255),
REGIONAL_OFFICE_NAME VARCHAR(255),
REGIONAL_OFFICE_CODE VARCHAR(255),
ICB_NAME VARCHAR(255),
ICB_CODE VARCHAR(255),
PCO_NAME VARCHAR(255),
PCO_CODE VARCHAR(255),
PRACTICE_NAME VARCHAR(255),
PRACTICE_CODE VARCHAR(255),
ADDRESS_1 VARCHAR(255),
ADDRESS_2 VARCHAR(255),
ADDRESS_3 VARCHAR(255),
ADDRESS_4 VARCHAR(255),
POSTCODE VARCHAR(255),
BNF_CHEMICAL_SUBSTANCE_CODE VARCHAR(255),
BNF_CHEMICAL_SUBSTANCE VARCHAR(255),
BNF_PRESENTATION_CODE VARCHAR(255),
BNF_PRESENTATION_NAME VARCHAR(255),
BNF_CHAPTER_PLUS_CODE VARCHAR(255),
QUANTITY VARCHAR(255),
ITEMS VARCHAR(255),
TOTAL_QUANTITY VARCHAR(255),
ADQ_USAGE VARCHAR(255),
NIC	VARCHAR(255),
ACTUAL_COST VARCHAR(255),
UNIDENTIFIED VARCHAR(255),
SNOMED_CODE VARCHAR(255)
);

/* =====================================================
   FIRST ATTEMPT - kept for the record, do not run.
   Loaded 97,998 rows but embedded commas inside quoted values
   (e.g. "NHS LEICESTER, LEICESTERSHIRE..." ICB name) were treated
   as separators, shifting all following columns one to the right.
   Caught by content verification, not by the row count.
   See README. Working version below with FORMAT='CSV'.

BULK INSERT stg_epd_raw
FROM 'C:\data\NHS\epd_sertraline_202604.csv'
WITH (
	FIRSTROW = 2,
	FIELDTERMINATOR = ',' ,
	ROWTERMINATOR = '0x0a' ,
	TABLOCK
	);

SELECT COUNT(*) FROM stg_epd_raw;
SELECT TOP 10 * FROM stg_epd_raw;

===================================================== */


-- Empty staging before reload (keeps structure, wipes rows)

TRUNCATE TABLE stg_epd_raw;


-- WORKING LOAD: FORMAT='CSV' + FIELDQUOTE make the parser quote-aware,
-- so commas inside quoted values are kept as part of the value

BULK INSERT stg_epd_raw
FROM 'C:\data\NHS\epd_sertraline_202604.csv'
WITH (
    FORMAT = 'CSV',
    FIELDQUOTE = '"',
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    TABLOCK
);

-- Verification 1: row count must match source file (expected 97,998)

SELECT COUNT(*) FROM stg_epd_raw;

-- Verification 2: content check - comma-containing values must sit whole
-- in their correct columns (the rows that broke in the first attempt)

SELECT TOP 5 *
FROM stg_epd_raw
WHERE PRACTICE_NAME LIKE '%LOFT%'
   OR ICB_NAME LIKE '%LEICESTER%';

-- Verification 3: SNOMED_CODE integrity - every value must convert to BIGINT.
-- TRY_CAST returns NULL for unconvertible values, so this counts corrupt rows.
-- Result on 19-07-2026: 0

SELECT COUNT(*)
FROM stg_epd_raw
WHERE TRY_CAST(SNOMED_CODE AS BIGINT) IS NULL;
