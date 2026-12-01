-- Thoracic cancer cohort: unique patients by death source.
WITH cohort AS (
  SELECT DISTINCT p.person_id
  FROM `@oncology_prod.@oncology_neuralframe.onc_neuralframe_case_diagnoses` AS nf
  INNER JOIN `@oncology_prod.@oncology_omop.person` AS p
    ON p.person_id = nf.person_id
  WHERE LOWER(nf.primarySiteDescription) LIKE '%lung%'
    OR LOWER(nf.primarySiteDescription) LIKE '%bronchus%'
    OR LOWER(nf.primarySiteDescription) LIKE '%thymus%'
),

omop_death AS (
  SELECT DISTINCT person_id
  FROM `@oncology_prod.@oncology_omop.death`
  WHERE death_date IS NOT NULL
),

ext_death AS (
  SELECT
    person_id,
    COUNT(*) AS n_ext,
    COUNTIF(external_death_record_source = 'Match on California Decedent Registry') AS n_cdph,
    COUNTIF(external_death_record_source = 'External Organization') AS n_care_everywhere,
    COUNTIF(external_death_record_source = 'DMF') AS n_dmf
  FROM `@oncology_prod.@oncology_omop._external_death_records`
  GROUP BY person_id
),

flags AS (
  SELECT
    c.person_id,
    IF(o.person_id IS NOT NULL, 1, 0) AS has_omop,
    IFNULL(e.n_ext, 0) AS n_ext,
    IFNULL(e.n_cdph, 0) AS n_cdph,
    IFNULL(e.n_care_everywhere, 0) AS n_care_everywhere,
    IFNULL(e.n_dmf, 0) AS n_dmf
  FROM cohort AS c
  LEFT JOIN omop_death AS o USING (person_id)
  LEFT JOIN ext_death AS e USING (person_id)
),

counts AS (
  SELECT 1 AS display_order, 'Thoracic cancer cohort' AS death_source, COUNT(*) AS n_unique_patients FROM flags
  UNION ALL
  SELECT 2, 'Any death source (combined)', COUNTIF(has_omop = 1 OR n_ext > 0) FROM flags
  UNION ALL
  SELECT 3, 'OMOP death', COUNTIF(has_omop = 1) FROM flags
  UNION ALL
  SELECT 4, 'External death records', COUNTIF(n_ext > 0) FROM flags
  UNION ALL
  SELECT 5, 'External: CDPH', COUNTIF(n_cdph > 0) FROM flags
  UNION ALL
  SELECT 6, 'External: Care Everywhere', COUNTIF(n_care_everywhere > 0) FROM flags
  UNION ALL
  SELECT 7, 'External: LADMF', COUNTIF(n_dmf > 0) FROM flags
)

SELECT
  display_order,
  death_source,
  n_unique_patients,
  ROUND(100 * n_unique_patients / MAX(IF(display_order = 1, n_unique_patients, NULL)) OVER (), 1) AS pct_of_cohort
FROM counts
ORDER BY display_order;
