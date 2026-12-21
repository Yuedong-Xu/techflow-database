-- ============================================================
-- TechFlow v3.0 — Missing SQL Topic Demonstrations
-- Sections 7.2.6 – 7.2.9
-- Run in Oracle SQL Developer against the TECHFLOW schema
-- ============================================================


-- ============================================================
-- 7.2.6  Subquery Demonstrations
-- ============================================================

-- (A) Scalar Subquery: Find candidates who scored above the overall average
SELECT c.first_name || ' ' || c.last_name AS candidate_name,
       ROUND(AVG(f.technical_score), 1)   AS avg_technical
FROM   Candidates c
JOIN   Applications a       ON c.candidate_id = a.candidate_id
JOIN   Interviews i         ON a.app_id       = i.app_id
JOIN   Interview_Feedback f ON i.interview_id  = f.interview_id
GROUP BY c.candidate_id, c.first_name, c.last_name
HAVING AVG(f.technical_score) > (
        SELECT AVG(technical_score) FROM Interview_Feedback
       )
ORDER BY avg_technical DESC;

-- (B) Correlated Subquery: Find candidates who applied to more than one job
SELECT c.first_name || ' ' || c.last_name AS candidate_name,
       c.email
FROM   Candidates c
WHERE  (SELECT COUNT(*)
        FROM   Applications a
        WHERE  a.candidate_id = c.candidate_id) > 1
ORDER BY c.last_name;

-- (C) IN Subquery: Find jobs that have at least one rejected application
SELECT j.job_id,
       j.job_title
FROM   Jobs j
WHERE  j.job_id IN (
        SELECT a.job_id
        FROM   Applications a
        WHERE  a.outcome = 'Rejected'
       )
ORDER BY j.job_id;


-- ============================================================
-- 7.2.7  MERGE Statement
-- ============================================================

-- MERGE: Upsert a candidate skill record.
-- If the candidate already has the skill, update proficiency.
-- If not, insert a new record.
-- (candidate_id = 1, skill_id = 3 as example)

MERGE INTO Candidate_Skills cs
USING (SELECT 1 AS candidate_id, 3 AS skill_id, 5 AS proficiency FROM DUAL) src
ON    (cs.candidate_id = src.candidate_id AND cs.skill_id = src.skill_id)
WHEN MATCHED THEN
    UPDATE SET cs.proficiency = src.proficiency
WHEN NOT MATCHED THEN
    INSERT (candidate_id, skill_id, proficiency)
    VALUES (src.candidate_id, src.skill_id, src.proficiency);

-- Verify the MERGE result
SELECT c.first_name || ' ' || c.last_name AS candidate_name,
       s.skill_name,
       cs.proficiency
FROM   Candidate_Skills cs
JOIN   Candidates c ON cs.candidate_id = c.candidate_id
JOIN   Skills s     ON cs.skill_id     = s.skill_id
WHERE  cs.candidate_id = 1
ORDER BY s.skill_name;


-- ============================================================
-- 7.2.8  TCL Commands (Transaction Control Language)
-- ============================================================

-- Demonstrate SAVEPOINT, ROLLBACK TO SAVEPOINT, and COMMIT

-- Step 1: Create a savepoint before any changes
SAVEPOINT before_changes;

-- Step 2: Update an application stage (simulate advancing a candidate)
UPDATE Applications
SET    stage_id = 3
WHERE  app_id = 1;

-- Step 3: Create another savepoint after the stage update
SAVEPOINT after_stage_update;

-- Step 4: Update the outcome (simulate a premature rejection — a mistake)
UPDATE Applications
SET    outcome = 'Rejected', reason_id = 1
WHERE  app_id = 1;

-- Step 5: Realize the rejection was a mistake — rollback to after_stage_update
ROLLBACK TO after_stage_update;

-- Step 6: Verify — stage update is kept, but rejection is undone
SELECT app_id, stage_id, outcome, reason_id
FROM   Applications
WHERE  app_id = 1;

-- Step 7: Commit the valid stage change
COMMIT;


-- ============================================================
-- 7.2.9  Single-Row & Group Functions
-- ============================================================

-- (A) Single-Row Functions: String, date, and numeric manipulation
SELECT c.first_name || ' ' || c.last_name              AS full_name,
       UPPER(c.email)                                    AS email_upper,
       LENGTH(c.first_name)                              AS name_length,
       ROUND(MONTHS_BETWEEN(SYSDATE, a.app_date), 1)    AS months_since_applied,
       NVL(c.phone, 'N/A')                              AS phone_display
FROM   Candidates c
JOIN   Applications a ON c.candidate_id = a.candidate_id
WHERE  ROWNUM <= 10
ORDER BY c.last_name;

-- (B) Group Functions: Aggregate recruitment metrics
SELECT COUNT(*)                                          AS total_applications,
       COUNT(DISTINCT candidate_id)                      AS unique_candidates,
       SUM(CASE WHEN outcome = 'Hired' THEN 1 ELSE 0 END)    AS total_hired,
       ROUND(AVG(CASE WHEN outcome = 'Hired' THEN 1.0 ELSE 0 END) * 100, 1)
                                                         AS hire_rate_pct,
       MIN(app_date)                                     AS earliest_application,
       MAX(app_date)                                     AS latest_application
FROM   Applications;
