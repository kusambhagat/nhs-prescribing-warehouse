# NHS Prescribing Data Warehouse

A SQL Server data warehouse built from real NHS prescribing data. It loads a raw CSV into a staging table, checks it, and models it as a star schema for analysis.

**Status: in progress.** The warehouse is built and loaded. Business analysis is under way.

| Stage | Status |
|---|---|
| Star schema design | Done |
| Staging load and checks | Done |
| Dimension and fact loads | Done |
| Business questions | 1 of 6 started |
| Power BI dashboard | Planned |

## The data

- **Source:** English Prescribing Dataset (EPD) with SNOMED Code, published by the NHS Business Services Authority
- **Scope:** sertraline (an antidepressant), England, April 2026
- **Size:** 97,998 rows, 7,032 practices, 16 products

The data is published by practice. It has no patient-level information.

## Star schema

```mermaid
erDiagram
    dim_date ||--o{ fact_prescriptions : date_key
    dim_practice ||--o{ fact_prescriptions : practice_code
    dim_drug ||--o{ fact_prescriptions : presentation_code

    fact_prescriptions {
        int date_key FK
        varchar practice_code FK
        char presentation_code FK
        bigint snomed_code
        int quantity
        int items
        int total_quantity
        decimal adq_usage
        decimal nic
        decimal actual_cost
        char unidentified_flag
    }
    dim_date {
        int date_key PK
        varchar year_month
        varchar month_name
    }
    dim_practice {
        varchar practice_code PK
        varchar practice_name
        varchar icb_name
        varchar regional_office_name
    }
    dim_drug {
        char presentation_code PK
        varchar presentation_name
        char is_branded
    }
```

**Grain:** one row per presentation, SNOMED code, quantity, practice and month.

## Problems I found and fixed

**1. The row count was right, but the data was wrong.**
The first load returned all 97,998 rows. A content check then showed that commas inside quoted names, such as the Leicester ICB, had pushed values into the wrong columns. I fixed it with `FORMAT = 'CSV'` and `FIELDQUOTE = '"'`, then checked the content again.

**2. My first primary key was not unique.**
I expected one row per presentation, quantity, practice and month. Testing this found 673 extra rows with a repeated key. The same presentation can have more than one SNOMED code, so I added `snomed_code` to the key.

**3. Excel damaged the SNOMED codes.**
Excel turned the long codes into scientific notation. The pipeline therefore loads the original CSV straight into SQL Server.

## Design decisions

- **Staging columns are all `VARCHAR(255)`**, so every row loads and can be checked before types are applied.
- **Checks run before the inserts.** These cover practices with conflicting details, rows with no matching dimension, and values that will not convert.
- **Unidentified practices stay in the data** with a flag, so totals remain complete.

## Business questions

**1. Are high-cost products used where cheaper equivalents exist?** (in progress)
- Branded tablets cost far more than generic tablets of the same strength. Lustral 100mg cost about £0.98 per tablet, and generic sertraline 100mg about £0.03.
- Liquid products cost £1.30 to £3.08 per ml. This cannot be compared directly with a price per tablet, so the next step is to compare cost per daily dose.

**2. How large is the gap between list price and actual cost, and does it vary by region?** (next)

## How to run it

You need SQL Server 2017 or later.

1. Extract `data/epd_sertraline_202604.csv.gz` to `C:\data\NHS\epd_sertraline_202604.csv`, or change the path in script 02.
2. Run the scripts in the `sql/` folder in order, from `01` to `05`.

| Script | What it does |
|---|---|
| `01_schema.sql` | Creates the database, fact table and dimensions |
| `02_load_staging.sql` | Loads the raw CSV and checks it |
| `03_load_dims.sql` | Loads the date, drug and practice dimensions |
| `04_load_fact.sql` | Checks for problems, then loads the fact table |
| `05_business_questions.sql` | Analysis queries |

## Next steps

- Finish the remaining business questions
- Add more months of data to show trends
- Build a Power BI dashboard

## Licence

Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Source: [NHSBSA Open Data Portal](https://opendata.nhsbsa.net/dataset/english-prescribing-dataset-epd-with-snomed-code).

## Author

**Kusam Bhagat**, Data Analyst: [LinkedIn](https://www.linkedin.com/in/kusam-bhagat) | [GitHub](https://github.com/kusambhagat)
