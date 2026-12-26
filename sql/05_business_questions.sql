USE nhs_prescribing;

GO

-- 1. Presentation mix & cost-efficiency: What is the prescribing mix across presentations of each drug,
--and are high-cost presentations used where cheaper equivalents exist?
SELECT 
	dd.presentation_name,  
	SUM(fp.total_quantity) as total_quantity, 
	SUM(fp.actual_cost) AS total_cost,
	(SUM(fp.actual_cost) / SUM(fp.total_quantity)) AS cost_per_unit,
	dd.is_branded
From dim_drug dd
JOIN fact_prescriptions fp 
ON fp.presentation_code = dd.presentation_code
GROUP BY dd.presentation_name, dd.is_branded
ORDER BY cost_per_unit DESC;

-- 2. NIC vs actual cost: How large is the gap between list price (NIC) and actual cost, and is the discount rate 
-- consistent across drugs and regions - or are some areas paying closer to list price?

SELECT 
	dd.presentation_name,
	dp.regional_office_name,
	SUM(fp.nic) AS total_nic,
	SUM(fp.actual_cost) AS total_actual_cost,
	(SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) AS discount_pct
FROM fact_prescriptions fp
JOIN dim_drug dd ON fp.presentation_code = dd.presentation_code
JOIN dim_practice dp ON fp.practice_code = dp.practice_code
GROUP BY dd.presentation_name, dp.regional_office_name
ORDER BY discount_pct;

-- 3. Total spend and overall discount by region.
-- Shows which regions have the largest and smallest discounts.
SELECT 
    dp.regional_office_name,
    SUM(fp.nic) AS total_nic, 
    SUM(fp.actual_cost) AS total_actual_cost,
    FORMAT(ROUND((SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) * 100, 2), 'N2') AS avg_discount_pct
FROM fact_prescriptions fp
JOIN dim_practice dp ON fp.practice_code = dp.practice_code  
GROUP BY dp.regional_office_name
ORDER BY (SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) DESC;

-- 4. Total spend and overall discount: generics vs brands.
-- Result: generics have a larger discount (12.99%) than brands (5.91%).
SELECT 
    dd.is_branded,
    SUM(fp.nic) AS total_nic, 
    SUM(fp.actual_cost) AS total_actual_cost,
    FORMAT(ROUND((SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) * 100, 2), 'N2') AS avg_discount_pct
FROM fact_prescriptions fp
JOIN dim_drug dd ON fp.presentation_code = dd.presentation_code
GROUP BY dd.is_branded
ORDER BY (SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic);

-- 5. Discount by month.
-- Only April 2026 is loaded, so there is no trend yet. Ready for more months.
SELECT 
    dd.year_month,
    SUM(fp.nic) AS total_nic, 
    SUM(fp.actual_cost) AS total_actual_cost,
    FORMAT(ROUND((SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) * 100, 2), 'N2') AS discount_pct
FROM fact_prescriptions fp
JOIN dim_date dd ON fp.date_key = dd.date_key
GROUP BY dd.year_month
ORDER BY dd.year_month;

-- -- 6. Discount by product type.
-- Shows which types of product get the largest and smallest discounts.
SELECT
    CASE
        WHEN dd.presentation_name NOT LIKE '%tablets%' THEN 'Liquids'
        WHEN dd.is_branded = 'Y' THEN 'Branded tablets'
        WHEN dd.presentation_name LIKE '%150mg%'
          OR dd.presentation_name LIKE '%200mg%' THEN 'Generic tablets 150/200mg'
        ELSE 'Generic tablets 25/50/100mg'
    END AS product_type,
    SUM(fp.nic) AS total_nic,
    SUM(fp.actual_cost) AS total_actual_cost,
    CAST((SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) * 100 AS DECIMAL(5,2)) AS discount_pct
FROM fact_prescriptions fp
JOIN dim_drug dd ON fp.presentation_code = dd.presentation_code
GROUP BY
    CASE
        WHEN dd.presentation_name NOT LIKE '%tablets%' THEN 'Liquids'
        WHEN dd.is_branded = 'Y' THEN 'Branded tablets'
        WHEN dd.presentation_name LIKE '%150mg%'
          OR dd.presentation_name LIKE '%200mg%' THEN 'Generic tablets 150/200mg'
        ELSE 'Generic tablets 25/50/100mg'
    END
ORDER BY discount_pct DESC;

-- 7. Liquid share and discount by region.
-- Checks whether regions with lower discounts spend more on liquids.
SELECT
    dp.regional_office_name,
    CAST(SUM(CASE WHEN dd.presentation_name NOT LIKE '%tablets%' THEN fp.nic ELSE 0 END)
         / SUM(fp.nic) * 100 AS DECIMAL(5,1)) AS liquid_share_pct,
    CAST((SUM(fp.nic) - SUM(fp.actual_cost)) / SUM(fp.nic) * 100 AS DECIMAL(5,2)) AS discount_pct
FROM fact_prescriptions fp
JOIN dim_drug dd ON fp.presentation_code = dd.presentation_code
JOIN dim_practice dp ON fp.practice_code = dp.practice_code
GROUP BY dp.regional_office_name
ORDER BY discount_pct DESC;
