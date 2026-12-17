-- =====================================================
-- 01_SCHEMA.SQL
-- NHS Prescribing star schema: 1 fact + 3 dimensions
-- Sertraline (BNF 0403), English Prescribing Dataset
-- Grain: presentation x quantity x practice x month x snomed_code
-- =====================================================

CREATE DATABASE nhs_prescribing;
GO 
USE nhs_prescribing;
GO

-- date dimension table

CREATE TABLE dim_date (
date_key INT PRIMARY KEY,
year_month VARCHAR(20)  NOT NULL,
[year] SMALLINT NOT NULL,
month_number TINYINT NOT NULL,
month_name VARCHAR(15) NOT NULL
)

-- drug dimension table

CREATE TABLE dim_drug (
presentation_code CHAR(15) PRIMARY KEY,
presentation_name VARCHAR(100) NOT NULL,
chemical_substance_code CHAR(9) NOT NULL,
chemical_substance VARCHAR(50) NOT NULL,
bnf_chapter_code VARCHAR(50) NOT NULL,
is_branded CHAR(1) NOT NULL CHECK (is_branded IN ('Y','N'))
)

-- practice dimension table

CREATE TABLE dim_practice (
 practice_code VARCHAR(10) PRIMARY KEY,
 practice_name VARCHAR(100) NOT NULL,
 postcode VARCHAR(8) NULL,
 pco_code VARCHAR(10) NOT NULL,
 pco_name VARCHAR(100) NOT NULL,
 icb_code VARCHAR(10) NOT NULL,
 icb_name VARCHAR(100) NOT NULL,
 regional_office_code VARCHAR(10) NOT NULL,
 regional_office_name VARCHAR(100) NOT NULL
 )

-- fact prescriptions table

CREATE TABLE fact_prescriptions(
date_key INT FOREIGN KEY REFERENCES dim_date,
practice_code VARCHAR(10) FOREIGN KEY REFERENCES dim_practice,
presentation_code CHAR(15) FOREIGN KEY REFERENCES dim_drug,
quantity INT NOT NULL,
items INT NOT NULL,
total_quantity INT NOT NULL,
adq_usage DECIMAL(10,2) NOT NULL,
nic DECIMAL(10,2) NOT NULL, 
actual_cost DECIMAL(12,4) NOT NULL,
snomed_code BIGINT NOT NULL,
unidentified_flag CHAR(1) NOT NULL CHECK (unidentified_flag IN ('Y','N')),
PRIMARY KEY (presentation_code, quantity, practice_code, date_key, snomed_code)
)
