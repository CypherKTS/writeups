-- =====================================================================
-- schema.sql  |  CPSC 33000 Student Records and Course Enrollment Database
-- SQLite. Run this FIRST, then sample_data.sql.
-- Foreign keys are OFF by default in SQLite, so every connection must run
-- PRAGMA foreign_keys = ON (app.py does this).
-- =====================================================================
PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------
-- grade_scale: defines the ORDER of letter grades (higher rank = better).
-- Plus/minus grades are ranked, so C (5) > C- (4) > D+ (3).
-- Also the list of VALID letter grades (enrollments.grade references it).
-- Assumption: Lewis grades are A..F with plus/minus and no D-. Confirm.
-- ---------------------------------------------------------------------
CREATE TABLE grade_scale (
    grade       TEXT    PRIMARY KEY,
    grade_rank  INTEGER NOT NULL UNIQUE CHECK (grade_rank > 0),
    is_passing  INTEGER NOT NULL CHECK (is_passing IN (0, 1))
);

INSERT INTO grade_scale (grade, grade_rank, is_passing) VALUES
    ('A', 11, 1), ('A-', 10, 1),
    ('B+', 9, 1), ('B', 8, 1), ('B-', 7, 1),
    ('C+', 6, 1), ('C', 5, 1), ('C-', 4, 1),
    ('D+', 3, 1), ('D', 2, 1),
    ('F', 1, 0);

-- ---------------------------------------------------------------------
-- terms
-- ---------------------------------------------------------------------
CREATE TABLE terms (
    term_id     INTEGER PRIMARY KEY,
    name        TEXT NOT NULL UNIQUE CHECK (length(trim(name)) > 0),
    start_date  TEXT NOT NULL CHECK (start_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
    end_date    TEXT NOT NULL CHECK (end_date   GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
    CHECK (end_date > start_date)
);

-- ---------------------------------------------------------------------
-- instructors, and advisors as a SUBTYPE of instructors.
-- A row in advisors = "this instructor also serves as an advisor".
-- students.advisor_id references advisors, so the database itself
-- guarantees a student's advisor is an instructor who serves as advisor.
-- ---------------------------------------------------------------------
CREATE TABLE instructors (
    instructor_id INTEGER PRIMARY KEY,
    first_name    TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
    last_name     TEXT NOT NULL CHECK (length(trim(last_name))  > 0)
);

CREATE TABLE advisors (
    instructor_id INTEGER PRIMARY KEY
        REFERENCES instructors (instructor_id) ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- students: advisor_id NULL = no current advisor (zero or one advisor).
-- ---------------------------------------------------------------------
CREATE TABLE students (
    student_id     INTEGER PRIMARY KEY,
    student_number TEXT NOT NULL UNIQUE CHECK (length(trim(student_number)) > 0),
    first_name     TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
    last_name      TEXT NOT NULL CHECK (length(trim(last_name))  > 0),
    email          TEXT NOT NULL UNIQUE COLLATE NOCASE CHECK (email LIKE '_%@_%._%'),
    advisor_id     INTEGER
        REFERENCES advisors (instructor_id) ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- courses: real Lewis University CPSC catalog data.
-- credits_min/credits_max: equal for fixed-credit courses (3,3);
-- variable-credit courses such as "1-3" use (1,3).
-- prereq_text: the ORIGINAL catalog prerequisite wording.
-- prereq_review_note: rules the structured table cannot fully express
-- (ask the instructor).
-- ---------------------------------------------------------------------
CREATE TABLE courses (
    course_id          INTEGER PRIMARY KEY,
    course_code        TEXT NOT NULL UNIQUE CHECK (length(trim(course_code)) > 0),
    title              TEXT NOT NULL CHECK (length(trim(title)) > 0),
    credits_min        INTEGER NOT NULL CHECK (credits_min > 0),
    credits_max        INTEGER NOT NULL CHECK (credits_max >= credits_min),
    prereq_text        TEXT,
    prereq_review_note TEXT
);

-- ---------------------------------------------------------------------
-- prerequisite_option: structured prerequisites.
--   * Rows with the SAME (course_id, group_no) are alternatives -> OR.
--   * DIFFERENT group_no values for a course must ALL be met  -> AND.
--   Example: "CPSC 28100 and (CPSC 20000 or DATA 20000 or ECEN 10000)"
--     group 1: CPSC 28100
--     group 2: CPSC 20000 | DATA 20000 | ECEN 10000
--   * req_course_id  : the required course is in our courses table (CPSC).
--   * req_external_code: required course is outside the CPSC list (DATA,
--     ECEN, MATH, INSY). The database holds no history for it, so an
--     external option can never be satisfied from our records.
--   * min_grade: minimum grade the catalog states. NULL = the catalog
--     states no minimum; the course must be Completed with a passing
--     grade (is_passing = 1). We do not invent a stricter requirement.
-- ---------------------------------------------------------------------
CREATE TABLE prerequisite_option (
    option_id         INTEGER PRIMARY KEY,
    course_id         INTEGER NOT NULL
        REFERENCES courses (course_id) ON DELETE CASCADE,
    group_no          INTEGER NOT NULL CHECK (group_no > 0),
    req_course_id     INTEGER REFERENCES courses (course_id) ON DELETE RESTRICT,
    req_external_code TEXT,
    min_grade         TEXT REFERENCES grade_scale (grade),
    CHECK ((req_course_id IS NOT NULL) + (req_external_code IS NOT NULL) = 1),
    CHECK (req_course_id IS NULL OR req_course_id <> course_id)
);

-- ---------------------------------------------------------------------
-- offerings: course + term + section, one instructor, positive capacity.
-- is_open = 1 means open for enrollment.
-- ---------------------------------------------------------------------
CREATE TABLE offerings (
    offering_id   INTEGER PRIMARY KEY,
    course_id     INTEGER NOT NULL REFERENCES courses (course_id)         ON DELETE RESTRICT,
    term_id       INTEGER NOT NULL REFERENCES terms (term_id)             ON DELETE RESTRICT,
    instructor_id INTEGER NOT NULL REFERENCES instructors (instructor_id) ON DELETE RESTRICT,
    section_code  TEXT    NOT NULL CHECK (length(trim(section_code)) > 0),
    capacity      INTEGER NOT NULL CHECK (capacity > 0),
    is_open       INTEGER NOT NULL DEFAULT 1 CHECK (is_open IN (0, 1)),
    UNIQUE (course_id, term_id, section_code)
);

-- ---------------------------------------------------------------------
-- enrollments: one student in one offering. UNIQUE pair = no duplicates.
-- Completed REQUIRES a valid grade; Enrolled/Withdrawn have NO grade.
-- ON DELETE RESTRICT: a student with enrollment history cannot be deleted.
-- ---------------------------------------------------------------------
CREATE TABLE enrollments (
    enrollment_id INTEGER PRIMARY KEY,
    student_id    INTEGER NOT NULL REFERENCES students (student_id)     ON DELETE RESTRICT,
    offering_id   INTEGER NOT NULL REFERENCES offerings (offering_id)   ON DELETE RESTRICT,
    status        TEXT    NOT NULL DEFAULT 'Enrolled'
        CHECK (status IN ('Enrolled', 'Completed', 'Withdrawn')),
    grade         TEXT REFERENCES grade_scale (grade),
    enrolled_at   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (student_id, offering_id),
    CHECK ((status = 'Completed' AND grade IS NOT NULL)
        OR (status <> 'Completed' AND grade IS NULL))
);

CREATE INDEX idx_students_advisor        ON students (advisor_id);
CREATE INDEX idx_offerings_course        ON offerings (course_id);
CREATE INDEX idx_offerings_term          ON offerings (term_id);
CREATE INDEX idx_prereq_course           ON prerequisite_option (course_id, group_no);
CREATE INDEX idx_enrollments_student     ON enrollments (student_id);
CREATE INDEX idx_enrollments_offering    ON enrollments (offering_id, status);

-- =====================================================================
-- TRIGGERS: business rules that plain constraints cannot express.
-- =====================================================================

-- Rule 3 + 4: checks on every NEW enrollment (duplicate, start status,
-- open offering, capacity, prerequisites).
CREATE TRIGGER trg_enrollment_before_insert
BEFORE INSERT ON enrollments
BEGIN
    SELECT RAISE(ABORT, 'Duplicate enrollment: this student already has a record for this offering')
     WHERE EXISTS (SELECT 1 FROM enrollments
                    WHERE student_id = NEW.student_id AND offering_id = NEW.offering_id);

    SELECT RAISE(ABORT, 'New enrollments must start with status Enrolled')
     WHERE NEW.status <> 'Enrolled';

    SELECT RAISE(ABORT, 'Offering is not open for enrollment')
     WHERE EXISTS (SELECT 1 FROM offerings
                    WHERE offering_id = NEW.offering_id AND is_open = 0);

    -- Only currently Enrolled students occupy seats.
    SELECT RAISE(ABORT, 'Offering is full')
     WHERE (SELECT COUNT(*) FROM enrollments
             WHERE offering_id = NEW.offering_id AND status = 'Enrolled')
         >= (SELECT capacity FROM offerings WHERE offering_id = NEW.offering_id);

    -- Prerequisites: every group_no (AND) needs at least one satisfied option (OR).
    -- An option is satisfied by a Completed enrollment in that course whose grade
    -- meets min_grade, or (min_grade NULL) is any passing grade.
    -- (Skipped when the student does not exist, so the foreign key reports that error.)
    SELECT RAISE(ABORT, 'Prerequisites not met')
     WHERE EXISTS (SELECT 1 FROM students WHERE student_id = NEW.student_id)
       AND EXISTS (
        SELECT 1
          FROM (SELECT DISTINCT group_no
                  FROM prerequisite_option
                 WHERE course_id = (SELECT course_id FROM offerings
                                     WHERE offering_id = NEW.offering_id)) g
         WHERE NOT EXISTS (
            SELECT 1
              FROM prerequisite_option po
             WHERE po.course_id = (SELECT course_id FROM offerings
                                    WHERE offering_id = NEW.offering_id)
               AND po.group_no = g.group_no
               AND po.req_course_id IS NOT NULL
               AND EXISTS (
                    SELECT 1
                      FROM enrollments e
                      JOIN offerings  o  ON o.offering_id = e.offering_id
                      JOIN grade_scale gs ON gs.grade = e.grade
                     WHERE e.student_id = NEW.student_id
                       AND e.status = 'Completed'
                       AND o.course_id = po.req_course_id
                       AND ( (po.min_grade IS NULL AND gs.is_passing = 1)
                          OR gs.grade_rank >= (SELECT grade_rank FROM grade_scale
                                                WHERE grade = po.min_grade) )))
     );
END;

-- Rule 3: Completed and Withdrawn records are history: no reactivation, no edits.
CREATE TRIGGER trg_enrollment_no_reactivate
BEFORE UPDATE ON enrollments
WHEN OLD.status IN ('Completed', 'Withdrawn')
BEGIN
    SELECT RAISE(ABORT, 'Completed and Withdrawn enrollments are history and cannot be changed');
END;

-- An enrollment cannot be moved to a different student or offering.
CREATE TRIGGER trg_enrollment_no_move
BEFORE UPDATE OF student_id, offering_id ON enrollments
WHEN NEW.student_id <> OLD.student_id OR NEW.offering_id <> OLD.offering_id
BEGIN
    SELECT RAISE(ABORT, 'An enrollment cannot be moved to a different student or offering');
END;

-- History cannot be deleted.
CREATE TRIGGER trg_enrollment_no_delete_history
BEFORE DELETE ON enrollments
WHEN OLD.status IN ('Completed', 'Withdrawn')
BEGIN
    SELECT RAISE(ABORT, 'Completed and Withdrawn enrollments are history and cannot be deleted');
END;
