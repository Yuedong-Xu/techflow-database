-- ============================================================
-- TechFlow v3.0 — Other Database Objects
-- Views, Indexes, Synonyms, Sequences, Triggers, Functions
-- Date: April 2026
-- ============================================================
-- Run AFTER TechFlow_DDL_v3.sql and TechFlow_DML_and_Queries_v3.sql
-- Connected as the TECHFLOW user.
-- ============================================================


-- ============================================================
-- SECTION 1: VIEWS
-- ============================================================

-- ------------------------------------------------------------
-- VIEW 1: Recruitment Funnel Summary
-- Shows application count and outcome breakdown per stage.
-- Used by: Dashboard, management reporting
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW VW_RECRUITMENT_FUNNEL AS
SELECT s.stage_id,
       s.stage_name,
       COUNT(a.app_id)                                        AS total_applications,
       SUM(CASE WHEN a.outcome = 'Pending'   THEN 1 ELSE 0 END) AS pending,
       SUM(CASE WHEN a.outcome = 'Hired'     THEN 1 ELSE 0 END) AS hired,
       SUM(CASE WHEN a.outcome = 'Rejected'  THEN 1 ELSE 0 END) AS rejected,
       SUM(CASE WHEN a.outcome = 'Withdrawn' THEN 1 ELSE 0 END) AS withdrawn
FROM   Application_Stages s
LEFT JOIN Applications a ON a.stage_id = s.stage_id
GROUP BY s.stage_id, s.stage_name;

-- ------------------------------------------------------------
-- VIEW 2: Candidate Interview Scores
-- Aggregates average scores per candidate across all interviews.
-- Joins the full FK chain: Candidates → Applications → Interviews → Feedback
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW VW_CANDIDATE_SCORES AS
SELECT c.candidate_id,
       c.first_name || ' ' || c.last_name AS candidate_name,
       c.email,
       COUNT(f.feedback_id)                AS total_reviews,
       ROUND(AVG(f.technical_score), 1)    AS avg_technical,
       ROUND(AVG(f.communication_score), 1) AS avg_communication,
       ROUND((AVG(f.technical_score) + AVG(f.communication_score)) / 2, 1)
                                           AS avg_overall
FROM   Candidates c
JOIN   Applications a        ON a.candidate_id = c.candidate_id
JOIN   Interviews i          ON i.app_id       = a.app_id
JOIN   Interview_Feedback f  ON f.interview_id  = i.interview_id
GROUP BY c.candidate_id, c.first_name, c.last_name, c.email;

-- ------------------------------------------------------------
-- VIEW 3: Rejection Analysis
-- Shows rejection reasons with frequency and percentage.
-- Used by: HR analytics, bias auditing
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW VW_REJECTION_ANALYSIS AS
SELECT rr.reason_id,
       rr.reason_desc,
       COUNT(a.app_id) AS total_rejections,
       ROUND(COUNT(a.app_id) * 100.0 /
             NULLIF((SELECT COUNT(*) FROM Applications WHERE outcome = 'Rejected'), 0), 1)
                       AS pct_of_rejections
FROM   Applications a
JOIN   Rejection_Reasons rr ON rr.reason_id = a.reason_id
WHERE  a.outcome = 'Rejected'
GROUP BY rr.reason_id, rr.reason_desc;

-- ------------------------------------------------------------
-- VIEW 4: Candidate Skills Summary
-- Flattened view of candidates with their skills and proficiency.
-- Used by: Skill-based candidate search
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW VW_CANDIDATE_SKILLS_DETAIL AS
SELECT c.candidate_id,
       c.first_name || ' ' || c.last_name AS candidate_name,
       s.skill_name,
       cs.proficiency,
       CASE cs.proficiency
         WHEN 1 THEN 'Beginner'
         WHEN 2 THEN 'Elementary'
         WHEN 3 THEN 'Intermediate'
         WHEN 4 THEN 'Advanced'
         WHEN 5 THEN 'Expert'
       END AS proficiency_level
FROM   Candidates c
JOIN   Candidate_Skills cs ON cs.candidate_id = c.candidate_id
JOIN   Skills s            ON s.skill_id      = cs.skill_id;

-- ------------------------------------------------------------
-- VIEW 5: Job Posting Overview
-- Enriches jobs with department, location, and application count.
-- Used by: Job listings page, recruiter dashboard
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW VW_JOB_OVERVIEW AS
SELECT j.job_id,
       j.job_title,
       d.dept_name,
       l.city || ', ' || NVL(l.state, l.country) AS location,
       j.posted_date,
       vi.platform_name AS source_platform,
       COUNT(a.app_id)  AS application_count
FROM   Jobs j
JOIN   Departments d         ON d.dept_id       = j.dept_id
JOIN   Locations l           ON l.loc_id        = j.loc_id
LEFT JOIN Vendor_Integrations vi ON vi.integration_id = j.integration_id
LEFT JOIN Applications a     ON a.job_id        = j.job_id
GROUP BY j.job_id, j.job_title, d.dept_name,
         l.city, l.state, l.country,
         j.posted_date, vi.platform_name;


-- ============================================================
-- SECTION 2: INDEXES
-- ============================================================
-- Oracle auto-creates indexes on PK and UNIQUE columns.
-- These indexes optimize FK lookups and common WHERE clauses.

-- Applications: most frequently joined and filtered table
CREATE INDEX idx_app_candidate  ON Applications (candidate_id);
CREATE INDEX idx_app_job        ON Applications (job_id);
CREATE INDEX idx_app_stage      ON Applications (stage_id);
CREATE INDEX idx_app_outcome    ON Applications (outcome);

-- Interviews: FK lookups from feedback and scheduling queries
CREATE INDEX idx_int_app        ON Interviews (app_id);
CREATE INDEX idx_int_user       ON Interviews (user_id);

-- Interview_Feedback: FK lookup from interview
CREATE INDEX idx_fb_interview   ON Interview_Feedback (interview_id);

-- Candidate_Skills: skill-based candidate search
CREATE INDEX idx_cs_skill       ON Candidate_Skills (skill_id);

-- Jobs: department and location filtering
CREATE INDEX idx_jobs_dept      ON Jobs (dept_id);
CREATE INDEX idx_jobs_loc       ON Jobs (loc_id);

-- Audit_Logs: user activity lookups and time-based queries
CREATE INDEX idx_audit_user     ON Audit_Logs (user_id);
CREATE INDEX idx_audit_time     ON Audit_Logs (action_timestamp);


-- ============================================================
-- SECTION 3: SEQUENCES
-- ============================================================
-- Note: All single-column PKs use GENERATED BY DEFAULT ON NULL
-- AS IDENTITY, which creates internal sequences automatically.
-- The following explicit sequence demonstrates the concept for
-- audit log numbering in triggers.

CREATE SEQUENCE seq_audit_log_action
  START WITH 1000
  INCREMENT BY 1
  NOCACHE
  NOCYCLE;


-- ============================================================
-- SECTION 4: SYNONYMS
-- ============================================================
-- Private synonyms provide shorthand names for views,
-- improving usability for recruiters running ad-hoc queries.

CREATE OR REPLACE SYNONYM funnel       FOR VW_RECRUITMENT_FUNNEL;
CREATE OR REPLACE SYNONYM scores       FOR VW_CANDIDATE_SCORES;
CREATE OR REPLACE SYNONYM rejections   FOR VW_REJECTION_ANALYSIS;
CREATE OR REPLACE SYNONYM skill_search FOR VW_CANDIDATE_SKILLS_DETAIL;
CREATE OR REPLACE SYNONYM job_overview FOR VW_JOB_OVERVIEW;


-- ============================================================
-- SECTION 5: TRIGGERS
-- ============================================================

-- ------------------------------------------------------------
-- TRIGGER 1: Auto-log application stage changes
-- Fires after any UPDATE on Applications, recording the
-- stage/outcome change in Audit_Logs for compliance.
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_application_update
AFTER UPDATE ON Applications
FOR EACH ROW
DECLARE
  v_desc VARCHAR2(255);
BEGIN
  v_desc := 'Application ' || :OLD.app_id ||
            ' updated: stage ' || :OLD.stage_id || ' -> ' || :NEW.stage_id ||
            ', outcome ' || :OLD.outcome || ' -> ' || :NEW.outcome;
  INSERT INTO Audit_Logs (user_id, action_description, target_table, target_record_id)
  VALUES (1, v_desc, 'Applications', :NEW.app_id);
END;
/

-- ------------------------------------------------------------
-- TRIGGER 2: Auto-log candidate deletion
-- Fires before DELETE on Candidates, recording who was removed.
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_candidate_delete
BEFORE DELETE ON Candidates
FOR EACH ROW
BEGIN
  INSERT INTO Audit_Logs (user_id, action_description, target_table, target_record_id)
  VALUES (1,
          'Deleted candidate: ' || :OLD.first_name || ' ' || :OLD.last_name ||
          ' (' || :OLD.email || ')',
          'Candidates',
          :OLD.candidate_id);
END;
/

-- ------------------------------------------------------------
-- TRIGGER 3: Validate feedback scores before insert
-- Ensures at least one score or comment is provided,
-- complementing the CHECK constraint with a clear error message.
-- ------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_validate_feedback
BEFORE INSERT OR UPDATE ON Interview_Feedback
FOR EACH ROW
BEGIN
  IF :NEW.technical_score IS NULL
     AND :NEW.communication_score IS NULL
     AND :NEW.comments IS NULL THEN
    RAISE_APPLICATION_ERROR(-20001,
      'Feedback must include at least one score or comment.');
  END IF;
END;
/


-- ============================================================
-- SECTION 6: STORED FUNCTIONS & PROCEDURES
-- ============================================================

-- ------------------------------------------------------------
-- FUNCTION: Get candidate overall score
-- Returns the average combined score for a given candidate_id.
-- Returns NULL if the candidate has no feedback.
-- Usage: SELECT fn_candidate_score(1) FROM DUAL;
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_candidate_score(
  p_candidate_id IN NUMBER
) RETURN NUMBER
IS
  v_score NUMBER;
BEGIN
  SELECT ROUND((AVG(f.technical_score) + AVG(f.communication_score)) / 2, 1)
  INTO   v_score
  FROM   Interview_Feedback f
  JOIN   Interviews i   ON i.interview_id = f.interview_id
  JOIN   Applications a ON a.app_id       = i.app_id
  WHERE  a.candidate_id = p_candidate_id;

  RETURN v_score;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END;
/

-- ------------------------------------------------------------
-- FUNCTION: Count applications by stage name
-- Returns total applications at a given stage.
-- Usage: SELECT fn_stage_count('Technical Interview') FROM DUAL;
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_stage_count(
  p_stage_name IN VARCHAR2
) RETURN NUMBER
IS
  v_count NUMBER;
BEGIN
  SELECT COUNT(a.app_id)
  INTO   v_count
  FROM   Applications a
  JOIN   Application_Stages s ON s.stage_id = a.stage_id
  WHERE  LOWER(s.stage_name) = LOWER(p_stage_name);

  RETURN v_count;
END;
/

-- ------------------------------------------------------------
-- PROCEDURE: Advance application to next pipeline stage
-- Moves an application to the next stage_id (e.g., 1→2, 2→3).
-- Raises error if already at the final stage (Hired).
-- Usage: EXEC sp_advance_stage(11);
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_advance_stage(
  p_app_id IN NUMBER
) IS
  v_current_stage NUMBER;
  v_max_stage     NUMBER;
BEGIN
  SELECT stage_id INTO v_current_stage
  FROM   Applications
  WHERE  app_id = p_app_id;

  SELECT MAX(stage_id) INTO v_max_stage
  FROM   Application_Stages;

  IF v_current_stage >= v_max_stage THEN
    RAISE_APPLICATION_ERROR(-20002,
      'Application is already at the final stage.');
  END IF;

  UPDATE Applications
  SET    stage_id = v_current_stage + 1
  WHERE  app_id = p_app_id;

  COMMIT;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003,
      'Application ID ' || p_app_id || ' not found.');
END;
/

-- ------------------------------------------------------------
-- PROCEDURE: Reject application with reason
-- Sets outcome to 'Rejected' and links to a rejection reason.
-- Usage: EXEC sp_reject_application(11, 1);
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_reject_application(
  p_app_id    IN NUMBER,
  p_reason_id IN NUMBER
) IS
BEGIN
  UPDATE Applications
  SET    outcome   = 'Rejected',
         reason_id = p_reason_id
  WHERE  app_id = p_app_id;

  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20003,
      'Application ID ' || p_app_id || ' not found.');
  END IF;

  COMMIT;
END;
/


-- ============================================================
-- VERIFICATION QUERIES
-- ============================================================

-- Test views
SELECT * FROM VW_RECRUITMENT_FUNNEL ORDER BY stage_id;
SELECT * FROM VW_CANDIDATE_SCORES ORDER BY avg_overall DESC;
SELECT * FROM VW_REJECTION_ANALYSIS ORDER BY total_rejections DESC;
SELECT * FROM VW_CANDIDATE_SKILLS_DETAIL WHERE skill_name = 'Python' ORDER BY proficiency DESC;
SELECT * FROM VW_JOB_OVERVIEW ORDER BY application_count DESC;

-- Test synonyms
SELECT * FROM funnel ORDER BY stage_id;
SELECT * FROM scores ORDER BY avg_overall DESC;

-- Test functions
SELECT fn_candidate_score(1) AS alice_score FROM DUAL;
SELECT fn_candidate_score(5) AS priya_score FROM DUAL;
SELECT fn_stage_count('Applied') AS applied_count FROM DUAL;
SELECT fn_stage_count('Hired') AS hired_count FROM DUAL;

-- Test procedure: advance application 11 from stage 3 to stage 4
-- EXEC sp_advance_stage(11);
-- SELECT app_id, stage_id, outcome FROM Applications WHERE app_id = 11;