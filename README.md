# NHS Prescribing Data Warehouse

A SQL Server data warehouse built from real NHS prescribing data. It loads a raw CSV into a staging table, checks it, and models it as a star schema for analysis.

**Main finding:** NHS England's sertraline prescribing cost £3.12 million in April 2026, 12.87% below list price. Regional discounts range from 11.48% to 13.57%, and the regions with the lowest discounts spend the largest share on liquid medicines, which get almost no discount.

**Status:** the warehouse and first round of SQL analysis are done. The Power BI dashboard is next.

| Stage | Status |
|---|---|
| Star schema design | Done |
| Staging load and checks | Done |
| Dimension and fact loads | Done |
| Business questions (SQL) | 7 queries done |
| Power BI dashboard | Next |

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

## Findings

All figures are for sertraline in England, April 2026. **NIC** (Net Ingredient Cost) is the list price. **Discount** is (NIC - actual cost) / NIC. The queries are in `sql/05_business_questions.sql`.

| Total list price (NIC) | Total actual cost | Difference | Overall discount |
|---:|---:|---:|---:|
| £3,576,668 | £3,116,183 | £460,485 | 12.87% |

### 1. Are high-cost products used where cheaper equivalents exist?

*Query 1*

Yes, but on a small scale.

- Lustral 100mg cost about £0.98 per tablet. Generic sertraline 100mg cost about £0.03.
- Branded products made up only 1.8% of actual cost (£55,040), so the possible saving from switching is limited.
- Liquids cost £1.30 to £3.08 per ml and made up 21.6% of actual cost. A price per ml cannot be compared directly with a price per tablet, so the next step is cost per daily dose.

### 2. How big is the gap between list price and actual cost?

*Queries 2, 4 and 6*

It depends mainly on the type of product.

| Product type | NIC | Actual cost | Discount |
|---|---:|---:|---:|
| Generic tablets, 25mg, 50mg and 100mg | £2,601,572 | £2,157,805 | 17.06% |
| Branded tablets (Lustral, Contulen) | £58,500 | £55,040 | 5.91% |
| Generic tablets, 150mg and 200mg | £243,264 | £231,035 | 5.03% |
| Liquids (all generic) | £673,331 | £672,304 | 0.15% |

Overall, generics had a larger discount (12.99%) than brands (5.91%).

### 3. Does the discount vary by region?

*Queries 3 and 7*

| Region | NIC | Actual cost | Discount | Liquids as % of NIC |
|---|---:|---:|---:|---:|
| South East | £556,973 | £481,395 | 13.57% | 17.1% |
| North West | £493,674 | £426,729 | 13.56% | 15.8% |
| London | £357,059 | £309,115 | 13.43% | 9.8% |
| South West | £347,328 | £300,901 | 13.37% | 16.8% |
| Midlands | £740,020 | £645,150 | 12.82% | 21.0% |
| East of England | £439,852 | £384,783 | 12.52% | 20.3% |
| North East and Yorkshire | £641,496 | £567,866 | 11.48% | 25.3% |

- The gap between the highest and lowest region is about 2 percentage points.
- The three regions with the lowest discounts have the highest share of liquids. This suggests that product mix explains much of the gap.
- Unidentified practices (£265 NIC, 8.18% discount) are included in the totals but left out of this table.

### How to read the discount

These discounts are not prices negotiated by each region. Since April 2024, NHSBSA has calculated actual cost using separate national deduction rates for generics, brands and zero-discount products, plus some extra payments such as containers ([NHSBSA explanation](https://www.nhsbsa.nhs.uk/epact2-changes-actual-cost-reporting-calculation-pharmacy-only-0)). A lower regional discount does not mean that a region is buying badly.

## Limitations

- The data covers one month, so it cannot show trends. The monthly query (Query 5) is ready for when more months are loaded.
- It covers one drug, so the results may not apply to other medicines.
- The data does not show why a product was prescribed. For example, some patients need a liquid because they cannot swallow tablets.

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
| `05_business_questions.sql` | Seven analysis queries behind the findings |

## Next steps

- Compare cost per daily dose for tablets and liquids
- Add more months of data to show trends
- Build a Power BI dashboard

## Licence

Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Source: [NHSBSA Open Data Portal](https://opendata.nhsbsa.net/dataset/english-prescribing-dataset-epd-with-snomed-code).

## Author

**Kusam Bhagat**, Data Analyst: [LinkedIn](https://www.linkedin.com/in/kusam-bhagat) | [GitHub](https://github.com/kusambhagat)
