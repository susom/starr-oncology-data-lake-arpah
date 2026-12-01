-- cohort_sql_file supplies one row per pediatric brain tumor patient.
SELECT
  (SELECT COUNT(*) FROM cohort) AS cohort_patients,
  COUNT(DISTINCT i.person_id) AS patients_with_images,
  COUNT(DISTINCT i.image_study_uid) AS study_count,
  COUNT(DISTINCT i.image_series_uid) AS series_count,
  ROUND(100 * SAFE_DIVIDE(COUNT(DISTINCT i.person_id), (SELECT COUNT(*) FROM cohort)), 1) AS percentage
FROM `@oncology_prod.@oncology_omop.image_occurrence` AS i
INNER JOIN cohort USING (person_id)
