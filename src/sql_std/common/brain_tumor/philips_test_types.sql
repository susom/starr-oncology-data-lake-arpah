-- Pediatric brain tumor cohort: Philips tests by test type, joined on person_id.
WITH tumor_conditions AS (
  SELECT
    co.person_id,
    co.condition_occurrence_id,
    co.condition_start_date
  FROM `@oncology_prod.@oncology_omop.condition_occurrence` AS co
  WHERE co.condition_concept_id IN (
    SELECT descendant_concept_id
    FROM `@oncology_prod.@oncology_omop.concept_ancestor`
    WHERE ancestor_concept_id IN (
      373724,
      4239871,
      4247822,
      36558882
    )
  )
),

dx_with_age AS (
  SELECT
    tc.*,
    DATE_DIFF(
      tc.condition_start_date,
      DATE(p.birth_datetime),
      YEAR
    ) - IF(
      FORMAT_DATE('%m%d', tc.condition_start_date)
        < FORMAT_DATE('%m%d', DATE(p.birth_datetime)),
      1,
      0
    ) AS age_at_diagnosis
  FROM tumor_conditions AS tc
  INNER JOIN `@oncology_prod.@oncology_omop.person` AS p
    USING (person_id)
  WHERE
    p.birth_datetime IS NOT NULL
    AND tc.condition_start_date IS NOT NULL
),

first_dx AS (
  SELECT *
  FROM dx_with_age
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY person_id
    ORDER BY condition_start_date, condition_occurrence_id
  ) = 1
),

cohort AS (
  SELECT person_id
  FROM first_dx
  WHERE age_at_diagnosis BETWEEN 0 AND 18
),

cohort_tests AS (
  SELECT
    phi.person_id,
    phi.test_type,
    phi.date_of_test
  FROM cohort AS c
  INNER JOIN `@oncology_prod.@oncology_philips.onc_philips_mtb_pat_diag_orders` AS phi
    ON c.person_id = phi.person_id
),

cohort_size AS (
  SELECT COUNT(*) AS n_cohort FROM cohort
)

SELECT
  1 AS display_order,
  'Any Philips test' AS test_type,
  COUNT(*) AS n_tests,
  COUNT(DISTINCT person_id) AS n_patients,
  MIN(date_of_test) AS min_order_date,
  MAX(date_of_test) AS max_order_date,
  ROUND(100 * COUNT(DISTINCT person_id) / ANY_VALUE((SELECT n_cohort FROM cohort_size)), 1) AS pct_of_cohort,
  ANY_VALUE((SELECT n_cohort FROM cohort_size)) AS n_cohort
FROM cohort_tests

UNION ALL

SELECT
  2 AS display_order,
  test_type,
  COUNT(*) AS n_tests,
  COUNT(DISTINCT person_id) AS n_patients,
  MIN(date_of_test) AS min_order_date,
  MAX(date_of_test) AS max_order_date,
  ROUND(100 * COUNT(DISTINCT person_id) / ANY_VALUE((SELECT n_cohort FROM cohort_size)), 1) AS pct_of_cohort,
  ANY_VALUE((SELECT n_cohort FROM cohort_size)) AS n_cohort
FROM cohort_tests
GROUP BY test_type

ORDER BY display_order, n_tests DESC;
