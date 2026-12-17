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

-- 2. (In progress) NIC vs actual cost: How large is the gap between list price (NIC) and actual cost, and is the discount rate 
-- consistent across drugs and regions - or are some areas paying closer to list price?
