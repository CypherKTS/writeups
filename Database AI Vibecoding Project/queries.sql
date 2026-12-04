-- =====================================================================
-- queries.sql  |  The six required queries (SQLite)
-- Run against the database built from schema.sql + sample_data.sql.
-- The literals below (e.g. 'an', 'S1001', 'CPSC 24500') are SAMPLE values:
-- change them to test other cases. app.py runs the same logic with
-- parameters (? / :name) instead of literals.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Q1  FILTER AND SORT: find students by a name search, sorted.
--     WHERE keeps rows matching the search text; LIKE '%an%' = "contains an".
--     ORDER BY sorts the survivors (last name, then first name).
--     Expected (sample): 4 rows: Blake (Jordan), Brooks (Ethan), Grant (Olivia), Tanaka (Zoe).
-- ---------------------------------------------------------------------
SELECT student_id, student_number, first_name, last_name, email
  FROM students
 WHERE first_name LIKE '%an%'
    OR last_name  LIKE '%an%'
    OR (first_name || ' ' || last_name) LIKE '%an%'
 ORDER BY last_name, first_name;

-- ---------------------------------------------------------------------
-- Q2  LEFT JOIN: ALL students with their current advisor's name from the
--     instructors table, including students with no advisor.
--     LEFT JOIN keeps every student; when advisor_id is NULL there is no
--     matching instructor row, so the advisor columns come back NULL
--     (shown as 'No advisor'). An INNER JOIN would drop those students.
--     Expected: 12 rows; S1010 Jordan Blake shows 'No advisor'.
-- ---------------------------------------------------------------------
SELECT s.student_number,
       s.first_name,
       s.last_name,
       COALESCE(i.first_name, 'No advisor') AS advisor_first_name,
       i.last_name                          AS advisor_last_name
  FROM students s
  LEFT JOIN instructors i ON i.instructor_id = s.advisor_id
 ORDER BY s.last_name, s.first_name;

-- ---------------------------------------------------------------------
-- Q3  JOIN: a selected offering's roster with student and course/term details.
--     Selected offering = CPSC 24500, Fall 2026, section 01 (change the 3 literals).
--     Five-table INNER JOIN: enrollments -> students, offerings -> courses, terms.
--     Expected: 4 rows (3 Enrolled: Patel, Kim, Ramirez; 1 Withdrawn: Brooks).
-- ---------------------------------------------------------------------
SELECT c.course_code, c.title, t.name AS term, o.section_code,
       s.student_number, s.first_name, s.last_name, s.email,
       e.status
  FROM enrollments e
  JOIN students  s ON s.student_id  = e.student_id
  JOIN offerings o ON o.offering_id = e.offering_id
  JOIN courses   c ON c.course_id   = o.course_id
  JOIN terms     t ON t.term_id     = o.term_id
 WHERE c.course_code  = 'CPSC 24500'
   AND t.name         = 'Fall 2026'
   AND o.section_code = '01'
 ORDER BY s.last_name, s.first_name;

-- ---------------------------------------------------------------------
-- Q4  COURSE HISTORY: one student's courses, terms, sections, statuses, grades.
--     Student = S1001 (Maya Chen). Ordered by term start date, then course.
--     Withdrawn/Enrolled rows show a NULL grade (blank) by design.
--     Expected: 6 rows: CPSC 20000 A, 21000 A-, 28100 B+, 33000 A, 24500 A- (all Completed)
--               and CPSC 32100 Fall 2026 (Enrolled, blank grade).
-- ---------------------------------------------------------------------
SELECT c.course_code, c.title, t.name AS term, o.section_code,
       e.status, e.grade,
       i.first_name || ' ' || i.last_name AS instructor
  FROM enrollments e
  JOIN students    s ON s.student_id    = e.student_id
  JOIN offerings   o ON o.offering_id   = e.offering_id
  JOIN courses     c ON c.course_id     = o.course_id
  JOIN terms       t ON t.term_id       = o.term_id
  JOIN instructors i ON i.instructor_id = o.instructor_id
 WHERE s.student_number = 'S1001'
 ORDER BY t.start_date, c.course_code;

-- ---------------------------------------------------------------------
-- Q5  AGGREGATION: each offering's currently-enrolled count and seats left,
--     INCLUDING offerings with no enrollments.
--     Key points:
--       * LEFT JOIN from offerings, so empty offerings still appear (count 0).
--       * 'Enrolled' filter is in the ON clause, NOT in WHERE. In WHERE it would
--         discard offerings whose only rows are Completed/Withdrawn (and empty ones).
--       * COUNT(e.enrollment_id) counts matched enrollments only (NULLs are not counted).
--       * GROUP BY offering_id gives one row per offering.
--     Expected: 14 rows; CPSC 24500 Fall 2026 shows 3 enrolled / 0 seats left
--               (the Withdrawn row does not occupy a seat); CPSC 33000 Fall 2026 shows 0 / 25.
-- ---------------------------------------------------------------------
SELECT o.offering_id, c.course_code, t.name AS term, o.section_code,
       o.capacity,
       COUNT(e.enrollment_id)                 AS enrolled_count,
       o.capacity - COUNT(e.enrollment_id)    AS seats_available,
       CASE o.is_open WHEN 1 THEN 'Open' ELSE 'Closed' END AS enrollment_status
  FROM offerings o
  JOIN courses c ON c.course_id = o.course_id
  JOIN terms   t ON t.term_id   = o.term_id
  LEFT JOIN enrollments e
         ON e.offering_id = o.offering_id
        AND e.status = 'Enrolled'
 GROUP BY o.offering_id, c.course_code, t.name, o.section_code, o.capacity, o.is_open
 ORDER BY t.start_date, c.course_code, o.section_code;

-- ---------------------------------------------------------------------
-- Q6  PREREQUISITE ELIGIBILITY (two statements).
--     Change the two literals in the params CTE. Sample: S1006 Noah Kim vs CPSC 44500
--     ("CPSC 33000 and (CPSC 23000 or CPSC 24500 or CPSC 24700)").
--
--     How it works:
--       * prerequisite_option holds one row per alternative. Same group_no = OR.
--         Different group_no = AND.
--       * An option is met when the student has a Completed enrollment in the
--         required course whose grade is >= the option's min_grade, comparing
--         grade_scale.grade_rank (so C > C- > D+). Letters are NEVER compared as text.
--         min_grade NULL = catalog states no minimum -> any passing grade (is_passing = 1).
--       * External courses (DATA/MATH/ECEN/INSY) have no history here, so they never count as met.
--       * A course is eligible when EVERY group has at least one met option
--         (a course with no prerequisites is always eligible).
--     Expected (sample): Noah has 33000 (B+) but only an in-progress 24500, so group 2
--     is unmet -> NOT ELIGIBLE. Try S1001 (Maya, completed 24500) -> ELIGIBLE.
--     Grade-boundary tests: S1004 Ethan (CPSC 20000 = D) -> CPSC 33000 ELIGIBLE;
--                           S1005 Ava   (CPSC 20000 = F) -> CPSC 33000 NOT ELIGIBLE.
-- ---------------------------------------------------------------------

-- Q6a  Detail: every prerequisite option, the student's best grade, and whether it is met.
WITH params AS (SELECT 'S1006' AS student_number, 'CPSC 44500' AS course_code),
target AS (
    SELECT s.student_id, c.course_id, s.student_number, c.course_code
      FROM params p
      JOIN students s ON s.student_number = p.student_number
      JOIN courses  c ON c.course_code    = p.course_code
),
best AS (
    SELECT po.option_id,
           (SELECT e.grade
              FROM enrollments e
              JOIN offerings   o ON o.offering_id = e.offering_id
              JOIN grade_scale g ON g.grade       = e.grade
             WHERE e.student_id = t.student_id
               AND e.status     = 'Completed'
               AND o.course_id  = po.req_course_id
             ORDER BY g.grade_rank DESC
             LIMIT 1) AS best_grade
      FROM target t
      JOIN prerequisite_option po ON po.course_id = t.course_id
)
SELECT t.student_number, t.course_code,
       po.group_no,
       COALESCE(rc.course_code, po.req_external_code || ' (outside CPSC)') AS required_course,
       COALESCE(po.min_grade, 'none stated (any passing grade)')           AS minimum_grade,
       b.best_grade,
       CASE
         WHEN b.best_grade IS NULL THEN 'NOT MET'
         WHEN po.min_grade IS NULL THEN
              CASE (SELECT is_passing FROM grade_scale WHERE grade = b.best_grade)
                   WHEN 1 THEN 'MET' ELSE 'NOT MET' END
         WHEN (SELECT grade_rank FROM grade_scale WHERE grade = b.best_grade)
              >= (SELECT grade_rank FROM grade_scale WHERE grade = po.min_grade) THEN 'MET'
         ELSE 'NOT MET'
       END AS option_result
  FROM target t
  JOIN prerequisite_option po ON po.course_id = t.course_id
  JOIN best b                 ON b.option_id  = po.option_id
  LEFT JOIN courses rc        ON rc.course_id = po.req_course_id
 ORDER BY po.group_no, po.option_id;

-- Q6b  Verdict: ELIGIBLE only if no prerequisite group is left unmet.
WITH params AS (SELECT 'S1006' AS student_number, 'CPSC 44500' AS course_code),
target AS (
    SELECT s.student_id, c.course_id, s.student_number, c.course_code
      FROM params p
      JOIN students s ON s.student_number = p.student_number
      JOIN courses  c ON c.course_code    = p.course_code
)
SELECT t.student_number, t.course_code,
       CASE WHEN EXISTS (
              SELECT 1
                FROM (SELECT DISTINCT group_no FROM prerequisite_option
                       WHERE course_id = t.course_id) g
               WHERE NOT EXISTS (
                      SELECT 1
                        FROM prerequisite_option po
                       WHERE po.course_id = t.course_id
                         AND po.group_no  = g.group_no
                         AND po.req_course_id IS NOT NULL
                         AND EXISTS (
                              SELECT 1
                                FROM enrollments e
                                JOIN offerings   o  ON o.offering_id = e.offering_id
                                JOIN grade_scale gs ON gs.grade      = e.grade
                               WHERE e.student_id = t.student_id
                                 AND e.status     = 'Completed'
                                 AND o.course_id  = po.req_course_id
                                 AND ( (po.min_grade IS NULL AND gs.is_passing = 1)
                                    OR gs.grade_rank >= (SELECT grade_rank FROM grade_scale
                                                          WHERE grade = po.min_grade) ))))
            THEN 'NOT ELIGIBLE' ELSE 'ELIGIBLE' END AS result
  FROM target t;
