-- =====================================================================
-- sample_data.sql  |  Run AFTER schema.sql
--
-- REAL DATA (Lewis University 2026 Undergraduate Catalog, CPSC courses):
--   course codes, titles, credits, and prerequisite wording.
--   Source: https://catalog.lewisu.edu/undergraduate/courses/cpsc/
--   (read from the catalog's published CPSC course PDF; accessed 2026-11-16).
--   The catalog text we read states NO minimum grade in any CPSC prerequisite,
--   so min_grade is NULL everywhere ("any passing grade"). If your instructor
--   or the live catalog shows a minimum, set it with one UPDATE, e.g.:
--     UPDATE prerequisite_option SET min_grade = 'C-'
--      WHERE course_id = (SELECT course_id FROM courses WHERE course_code='CPSC 21000');
--
-- SAMPLE (FICTIONAL) DATA - NOT Lewis's actual schedule or records:
--   terms/dates, sections, instructors, advisors, students, enrollments, grades.
--   Replace student names with your group members if you like.
-- =====================================================================
PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------
-- Terms (fictional dates). Today is inside Fall 2026.
-- ---------------------------------------------------------------------
INSERT INTO terms (term_id, name, start_date, end_date) VALUES
    (1, 'Fall 2025',   '2025-08-25', '2025-12-12'),
    (2, 'Spring 2026', '2026-01-12', '2026-05-08'),
    (3, 'Summer 2026', '2026-05-18', '2026-08-07'),
    (4, 'Fall 2026',   '2026-08-24', '2026-12-11'),
    (5, 'Spring 2027', '2027-01-11', '2027-05-07');

-- ---------------------------------------------------------------------
-- Instructors (fictional). 1-3 also serve as advisors; 4-5 do not.
-- Instructor 3 advises no students (advisor with zero students).
-- ---------------------------------------------------------------------
INSERT INTO instructors (instructor_id, first_name, last_name) VALUES
    (1, 'Alan',   'Reyes'),
    (2, 'Priya',  'Natarajan'),
    (3, 'Marcus', 'Webb'),
    (4, 'Elena',  'Kowalski'),
    (5, 'Daniel', 'Okafor');

INSERT INTO advisors (instructor_id) VALUES (1), (2), (3);

-- ---------------------------------------------------------------------
-- Courses: ALL CPSC courses in the 2026 undergraduate catalog.
-- (code, title, credits_min, credits_max, original prerequisite wording, review note)
-- ---------------------------------------------------------------------
INSERT INTO courses (course_code, title, credits_min, credits_max, prereq_text, prereq_review_note) VALUES
 ('CPSC 19600', 'Topics in Computer Science', 1, 3, NULL, NULL),
 ('CPSC 20000', 'Introduction to Computer Science', 3, 3, NULL, NULL),
 ('CPSC 20200', 'Fundamentals of Artificial Intelligence', 3, 3, NULL, NULL),
 ('CPSC 21000', 'Programming Fundamentals', 3, 3, 'CPSC 20000 or CPSC 31500 or DATA 20000 or ECEN 10000', NULL),
 ('CPSC 22000', 'Introduction to Linux', 3, 3, NULL, NULL),
 ('CPSC 23000', '.NET Programming', 3, 3, 'CPSC 21000 or DATA 23500', NULL),
 ('CPSC 24500', 'Object-Oriented Programming', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 24700', 'Web and Distributed Programming', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 25000', 'File Systems and Digital Forensics', 3, 3, 'CPSC 20000 or DATA 20000 or ECEN 10000', NULL),
 ('CPSC 28100', 'Introduction to Networks', 3, 3, 'CPSC 20000 or ECEN 10000 or DATA 20000', NULL),
 ('CPSC 28200', 'Switching, Routing, and Wireless Essentials', 3, 3, 'CPSC 28100', NULL),
 ('CPSC 29700', 'Special Topic: Computer Science', 3, 3, NULL, NULL),
 ('CPSC 30000', 'Computer Organization', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 31500', 'Scientific Computing', 3, 3, 'MATH 20400 or MATH 20600 or MATH 20900', NULL),
 ('CPSC 32100', 'Cybersecurity Essentials', 3, 3, 'CPSC 28100 and (CPSC 20000 or DATA 20000 or ECEN 10000)', NULL),
 ('CPSC 33000', 'Database Systems', 3, 3, 'CPSC 20000 or DATA 20000 or ECEN 10000', NULL),
 ('CPSC 34000', 'Algorithms and Data Structures', 3, 3, 'CPSC 21000 and MATH 21000', NULL),
 ('CPSC 35000', 'Operating Systems', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 35500', 'Cloud Computing and Virtualization', 3, 3, 'CPSC 35000', NULL),
 ('CPSC 36000', 'Programming Tools and Techniques', 3, 3, 'CPSC 24500 or CPSC 23000 or CPSC 24700', NULL),
 ('CPSC 38200', 'Network Security', 3, 3, 'CPSC 28200', NULL),
 ('CPSC 40100', 'Introduction to Transformer Models', 3, 3, 'DATA 36000', NULL),
 ('CPSC 40200', 'Emerging Trends in Artificial Intelligence', 3, 3, 'CPSC 47000 or DATA 36000', NULL),
 ('CPSC 41000', 'Video Game Programming 1', 3, 3, 'CPSC 24500 or CPSC 23000 or CPSC 24700', NULL),
 ('CPSC 41500', 'Video Game Programming 2', 3, 3, 'CPSC 41000', NULL),
 ('CPSC 41700', 'Mobile Application Development', 3, 3, 'CPSC 24500 or CPSC 23000 or CPSC 24700', NULL),
 ('CPSC 42100', 'Advanced Cybersecurity', 3, 3, 'CPSC 42000 and CPSC 21000',
    'Catalog references CPSC 42000, which is not in the 2026 CPSC course list (Cybersecurity Essentials is CPSC 32100 in 2026; it was CPSC 42000 in the 2024-2025 catalog). Modeled as written; ask instructor.'),
 ('CPSC 42200', 'Wireless Security', 3, 3, 'INSY 33500 or CPSC 42000',
    'References CPSC 42000, not in the 2026 CPSC course list (see CPSC 42100). Ask instructor.'),
 ('CPSC 42300', 'Ethical Hacking', 3, 3, 'CPSC 20000 or DATA 20000 or ECEN 10000', NULL),
 ('CPSC 42500', 'Encryption and Authentication Systems', 3, 3, 'MATH 21000 and (CPSC 20000 or DATA 20000 or ECEN 10000)', NULL),
 ('CPSC 42600', 'Mobile Device Forensics', 3, 3, 'CPSC 20000 or DATA 20000 or ECEN 10000', NULL),
 ('CPSC 42700', 'Programming for Penetration Testing', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 42800', 'Programming for Digital Forensics', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 43000', 'Computer Graphics Programming', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 44000', 'Software Engineering', 3, 3, 'CPSC 24500 or CPSC 23000 or CPSC 24700', NULL),
 ('CPSC 44500', 'Application Frameworks', 3, 3, 'CPSC 33000 and (CPSC 23000 or CPSC 24500 or CPSC 24700)', NULL),
 ('CPSC 44800', 'Introduction to Malware Analysis and Reverse Engineering', 3, 3, NULL, NULL),
 ('CPSC 46000', 'Programming Languages', 3, 3, 'CPSC 24500 or CPSC 23000 or CPSC 24700', NULL),
 ('CPSC 46500', 'Theory of Algorithms and Computation', 3, 3, 'CPSC 34000', NULL),
 ('CPSC 47000', 'Artificial Intelligence', 3, 3, 'CPSC 21000 and (MATH 31000 or MATH 21000)', NULL),
 ('CPSC 48000', 'Client-Server Computing', 3, 3, 'CPSC 21000', NULL),
 ('CPSC 48500', 'Enterprise Networking, Security and Automation', 3, 3, 'CPSC 28100', NULL),
 ('CPSC 49000', 'Compiler Construction', 3, 3, 'CPSC 46000', NULL),
 ('CPSC 49200', 'Software Systems Capstone Project', 3, 3, 'CPSC 44000 or CPSC 36000 or CPSC 44500', NULL),
 ('CPSC 49300', 'Computer Infrastructure Capstone Project', 3, 3, 'CPSC 28100 or CPSC 42000 or CPSC 48000',
    'References CPSC 42000, not in the 2026 CPSC course list (see CPSC 42100). Ask instructor.'),
 ('CPSC 49400', 'CS+X Capstone', 3, 3, NULL, NULL),
 ('CPSC 49500', 'Artificial Intelligence Capstone Project', 3, 3, 'CPSC 40200 or CPSC 47000 or DATA 36000', NULL),
 ('CPSC 49600', 'Topics in Computer Science', 1, 3, NULL, NULL),
 ('CPSC 49700', 'Research in Computer Science', 3, 3, 'CPSC 34000 (may be taken concurrently)',
    'Catalog allows taking CPSC 34000 concurrently. This database requires it to be Completed (concurrent enrollment is NOT modeled). Ask instructor.'),
 ('CPSC 49800', 'Computer Science Internship', 1, 3, NULL,
    'No course prerequisite; catalog lists program restriction (Computer Science) and class restriction (Junior or Senior). Not modeled.'),
 ('CPSC 49900', 'Independent Study in Computer Science', 1, 3, NULL,
    'No course prerequisite; catalog lists class restriction (Junior or Senior). Not modeled.');

-- ---------------------------------------------------------------------
-- Structured prerequisites (same (course, group) = OR; different groups = AND).
-- ext_code is used when the required course is not a CPSC course in our table.
-- min_grade is NULL: the catalog states no minimum grade.
-- ---------------------------------------------------------------------
WITH v(course_code, grp, req_code, ext_code, min_grade) AS (VALUES
 ('CPSC 21000', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 21000', 1, 'CPSC 31500', NULL, NULL),
 ('CPSC 21000', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 21000', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 23000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 23000', 1, NULL, 'DATA 23500', NULL),
 ('CPSC 24500', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 24700', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 25000', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 25000', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 25000', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 28100', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 28100', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 28100', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 28200', 1, 'CPSC 28100', NULL, NULL),
 ('CPSC 30000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 31500', 1, NULL, 'MATH 20400', NULL),
 ('CPSC 31500', 1, NULL, 'MATH 20600', NULL),
 ('CPSC 31500', 1, NULL, 'MATH 20900', NULL),
 ('CPSC 32100', 1, 'CPSC 28100', NULL, NULL),
 ('CPSC 32100', 2, 'CPSC 20000', NULL, NULL),
 ('CPSC 32100', 2, NULL, 'DATA 20000', NULL),
 ('CPSC 32100', 2, NULL, 'ECEN 10000', NULL),
 ('CPSC 33000', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 33000', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 33000', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 34000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 34000', 2, NULL, 'MATH 21000', NULL),
 ('CPSC 35000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 35500', 1, 'CPSC 35000', NULL, NULL),
 ('CPSC 36000', 1, 'CPSC 24500', NULL, NULL),
 ('CPSC 36000', 1, 'CPSC 23000', NULL, NULL),
 ('CPSC 36000', 1, 'CPSC 24700', NULL, NULL),
 ('CPSC 38200', 1, 'CPSC 28200', NULL, NULL),
 ('CPSC 40100', 1, NULL, 'DATA 36000', NULL),
 ('CPSC 40200', 1, 'CPSC 47000', NULL, NULL),
 ('CPSC 40200', 1, NULL, 'DATA 36000', NULL),
 ('CPSC 41000', 1, 'CPSC 24500', NULL, NULL),
 ('CPSC 41000', 1, 'CPSC 23000', NULL, NULL),
 ('CPSC 41000', 1, 'CPSC 24700', NULL, NULL),
 ('CPSC 41500', 1, 'CPSC 41000', NULL, NULL),
 ('CPSC 41700', 1, 'CPSC 24500', NULL, NULL),
 ('CPSC 41700', 1, 'CPSC 23000', NULL, NULL),
 ('CPSC 41700', 1, 'CPSC 24700', NULL, NULL),
 ('CPSC 42100', 1, NULL, 'CPSC 42000', NULL),
 ('CPSC 42100', 2, 'CPSC 21000', NULL, NULL),
 ('CPSC 42200', 1, NULL, 'INSY 33500', NULL),
 ('CPSC 42200', 1, NULL, 'CPSC 42000', NULL),
 ('CPSC 42300', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 42300', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 42300', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 42500', 1, NULL, 'MATH 21000', NULL),
 ('CPSC 42500', 2, 'CPSC 20000', NULL, NULL),
 ('CPSC 42500', 2, NULL, 'DATA 20000', NULL),
 ('CPSC 42500', 2, NULL, 'ECEN 10000', NULL),
 ('CPSC 42600', 1, 'CPSC 20000', NULL, NULL),
 ('CPSC 42600', 1, NULL, 'DATA 20000', NULL),
 ('CPSC 42600', 1, NULL, 'ECEN 10000', NULL),
 ('CPSC 42700', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 42800', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 43000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 44000', 1, 'CPSC 24500', NULL, NULL),
 ('CPSC 44000', 1, 'CPSC 23000', NULL, NULL),
 ('CPSC 44000', 1, 'CPSC 24700', NULL, NULL),
 ('CPSC 44500', 1, 'CPSC 33000', NULL, NULL),
 ('CPSC 44500', 2, 'CPSC 23000', NULL, NULL),
 ('CPSC 44500', 2, 'CPSC 24500', NULL, NULL),
 ('CPSC 44500', 2, 'CPSC 24700', NULL, NULL),
 ('CPSC 46000', 1, 'CPSC 24500', NULL, NULL),
 ('CPSC 46000', 1, 'CPSC 23000', NULL, NULL),
 ('CPSC 46000', 1, 'CPSC 24700', NULL, NULL),
 ('CPSC 46500', 1, 'CPSC 34000', NULL, NULL),
 ('CPSC 47000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 47000', 2, NULL, 'MATH 31000', NULL),
 ('CPSC 47000', 2, NULL, 'MATH 21000', NULL),
 ('CPSC 48000', 1, 'CPSC 21000', NULL, NULL),
 ('CPSC 48500', 1, 'CPSC 28100', NULL, NULL),
 ('CPSC 49000', 1, 'CPSC 46000', NULL, NULL),
 ('CPSC 49200', 1, 'CPSC 44000', NULL, NULL),
 ('CPSC 49200', 1, 'CPSC 36000', NULL, NULL),
 ('CPSC 49200', 1, 'CPSC 44500', NULL, NULL),
 ('CPSC 49300', 1, 'CPSC 28100', NULL, NULL),
 ('CPSC 49300', 1, NULL, 'CPSC 42000', NULL),
 ('CPSC 49300', 1, 'CPSC 48000', NULL, NULL),
 ('CPSC 49500', 1, 'CPSC 40200', NULL, NULL),
 ('CPSC 49500', 1, 'CPSC 47000', NULL, NULL),
 ('CPSC 49500', 1, NULL, 'DATA 36000', NULL),
 ('CPSC 49700', 1, 'CPSC 34000', NULL, NULL)
)
INSERT INTO prerequisite_option (course_id, group_no, req_course_id, req_external_code, min_grade)
SELECT c.course_id, v.grp, r.course_id, v.ext_code, v.min_grade
  FROM v
  JOIN courses c ON c.course_code = v.course_code
  LEFT JOIN courses r ON r.course_code = v.req_code;

-- ---------------------------------------------------------------------
-- Students (fictional). S1010 has NO advisor and NO enrollments.
-- Advisor 3 has no students.
-- ---------------------------------------------------------------------
INSERT INTO students (student_id, student_number, first_name, last_name, email, advisor_id) VALUES
    (1,  'S1001', 'Maya',     'Chen',     'maya.chen@example.edu',     1),
    (2,  'S1002', 'Liam',     'Patel',    'liam.patel@example.edu',    1),
    (3,  'S1003', 'Sofia',    'Ramirez',  'sofia.ramirez@example.edu', 2),
    (4,  'S1004', 'Ethan',    'Brooks',   'ethan.brooks@example.edu',  2),
    (5,  'S1005', 'Ava',      'Nguyen',   'ava.nguyen@example.edu',    1),
    (6,  'S1006', 'Noah',     'Kim',      'noah.kim@example.edu',      2),
    (7,  'S1007', 'Isabella', 'Rossi',    'isabella.rossi@example.edu',1),
    (8,  'S1008', 'Lucas',    'Foster',   'lucas.foster@example.edu',  1),
    (9,  'S1009', 'Olivia',   'Grant',    'olivia.grant@example.edu',  2),
    (10, 'S1010', 'Jordan',   'Blake',    'jordan.blake@example.edu',  NULL),
    (11, 'S1011', 'Zoe',      'Tanaka',   'zoe.tanaka@example.edu',    1),
    (12, 'S1012', 'Henry',    'Walker',   'henry.walker@example.edu',  2);

-- ---------------------------------------------------------------------
-- Offerings (fictional sections). All are created OPEN so history can be
-- loaded through the normal enrollment rules; past terms are closed at the end.
-- (course, term, section, instructor_id, capacity, is_open)
-- ---------------------------------------------------------------------
WITH v(ccode, tname, sec, instr, cap, open_flag) AS (VALUES
 ('CPSC 20000', 'Fall 2025',   '01', 1, 30, 1),
 ('CPSC 20000', 'Fall 2025',   '02', 5, 30, 1),
 ('CPSC 21000', 'Spring 2026', '01', 1, 25, 1),
 ('CPSC 28100', 'Spring 2026', '01', 5, 25, 1),
 ('CPSC 33000', 'Spring 2026', '01', 2, 25, 1),
 ('CPSC 24500', 'Summer 2026', '01', 1, 15, 1),
 ('CPSC 24500', 'Fall 2026',   '01', 1,  3, 1),   -- small: becomes FULL
 ('CPSC 28200', 'Fall 2026',   '01', 5, 20, 1),
 ('CPSC 32100', 'Fall 2026',   '01', 4, 20, 1),
 ('CPSC 33000', 'Fall 2026',   '01', 2, 25, 1),   -- no enrollments yet
 ('CPSC 35000', 'Fall 2026',   '01', 1, 20, 1),
 ('CPSC 44500', 'Fall 2026',   '01', 2, 20, 1),   -- no enrollments yet
 ('CPSC 44000', 'Fall 2026',   '01', 4, 20, 0),   -- CLOSED offering
 ('CPSC 36000', 'Spring 2027', '01', 1, 20, 1)    -- no enrollments yet
)
INSERT INTO offerings (course_id, term_id, instructor_id, section_code, capacity, is_open)
SELECT c.course_id, t.term_id, v.instr, v.sec, v.cap, v.open_flag
  FROM v
  JOIN courses c ON c.course_code = v.ccode
  JOIN terms   t ON t.name = v.tname;

-- ---------------------------------------------------------------------
-- Enrollment history. Loaded through the REAL rules: every row is inserted as
-- Enrolled (prerequisite, capacity, open checks fire), then changed to
-- Completed (+grade) or Withdrawn. Terms are loaded oldest first so earlier
-- courses are Completed before later ones require them.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE hist (
    snum TEXT, ccode TEXT, tname TEXT, sec TEXT,
    final_status TEXT, grade TEXT
);

INSERT INTO hist (snum, ccode, tname, sec, final_status, grade) VALUES
 -- Fall 2025: CPSC 20000 (grades cover A down to F)
 ('S1001','CPSC 20000','Fall 2025','01','Completed','A'),
 ('S1002','CPSC 20000','Fall 2025','01','Completed','B'),
 ('S1003','CPSC 20000','Fall 2025','01','Completed','C'),
 ('S1004','CPSC 20000','Fall 2025','01','Completed','D'),
 ('S1005','CPSC 20000','Fall 2025','02','Completed','F'),
 ('S1006','CPSC 20000','Fall 2025','02','Completed','A-'),
 ('S1007','CPSC 20000','Fall 2025','02','Completed','B+'),
 ('S1008','CPSC 20000','Fall 2025','01','Completed','A'),
 ('S1009','CPSC 20000','Fall 2025','02','Completed','B'),
 ('S1011','CPSC 20000','Fall 2025','01','Completed','A'),
 ('S1012','CPSC 20000','Fall 2025','02','Completed','C+'),
 -- Spring 2026
 ('S1001','CPSC 21000','Spring 2026','01','Completed','A-'),
 ('S1002','CPSC 21000','Spring 2026','01','Completed','C+'),
 ('S1003','CPSC 21000','Spring 2026','01','Completed','C-'),
 ('S1004','CPSC 21000','Spring 2026','01','Completed','D+'),
 ('S1006','CPSC 21000','Spring 2026','01','Completed','B'),
 ('S1008','CPSC 21000','Spring 2026','01','Completed','A'),
 ('S1009','CPSC 21000','Spring 2026','01','Completed','B-'),
 ('S1011','CPSC 21000','Spring 2026','01','Completed','A'),
 ('S1012','CPSC 21000','Spring 2026','01','Withdrawn',NULL),
 ('S1001','CPSC 28100','Spring 2026','01','Completed','B+'),
 ('S1002','CPSC 28100','Spring 2026','01','Completed','B-'),
 ('S1007','CPSC 28100','Spring 2026','01','Completed','A'),
 ('S1011','CPSC 28100','Spring 2026','01','Completed','A-'),
 ('S1001','CPSC 33000','Spring 2026','01','Completed','A'),
 ('S1006','CPSC 33000','Spring 2026','01','Completed','B+'),
 ('S1009','CPSC 33000','Spring 2026','01','Completed','B'),
 -- Summer 2026
 ('S1001','CPSC 24500','Summer 2026','01','Completed','A-'),
 ('S1008','CPSC 24500','Summer 2026','01','Completed','B'),
 ('S1011','CPSC 24500','Summer 2026','01','Completed','A'),
 -- Fall 2026: one withdrawn record (does not occupy a seat) ...
 ('S1004','CPSC 24500','Fall 2026','01','Withdrawn',NULL),
 -- ... and current enrollments (grade NULL, status stays Enrolled)
 ('S1002','CPSC 24500','Fall 2026','01','Enrolled',NULL),
 ('S1006','CPSC 24500','Fall 2026','01','Enrolled',NULL),
 ('S1003','CPSC 24500','Fall 2026','01','Enrolled',NULL),
 ('S1007','CPSC 28200','Fall 2026','01','Enrolled',NULL),
 ('S1011','CPSC 32100','Fall 2026','01','Enrolled',NULL),
 ('S1001','CPSC 32100','Fall 2026','01','Enrolled',NULL),
 ('S1009','CPSC 35000','Fall 2026','01','Enrolled',NULL),
 ('S1008','CPSC 35000','Fall 2026','01','Enrolled',NULL);

CREATE TEMP VIEW hist_resolved AS
SELECT s.student_id, o.offering_id, h.tname, h.final_status, h.grade
  FROM hist h
  JOIN students  s ON s.student_number = h.snum
  JOIN courses   c ON c.course_code    = h.ccode
  JOIN terms     t ON t.name           = h.tname
  JOIN offerings o ON o.course_id = c.course_id
                  AND o.term_id   = t.term_id
                  AND o.section_code = h.sec;

-- ===== Fall 2025 =====
INSERT INTO enrollments (student_id, offering_id)
SELECT student_id, offering_id FROM hist_resolved
 WHERE tname = 'Fall 2025' AND final_status <> 'Enrolled';
UPDATE enrollments
   SET status = (SELECT r.final_status FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id),
       grade  = (SELECT r.grade FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id)
 WHERE (student_id, offering_id) IN
       (SELECT student_id, offering_id FROM hist_resolved
         WHERE tname = 'Fall 2025' AND final_status <> 'Enrolled');

-- ===== Spring 2026 =====
INSERT INTO enrollments (student_id, offering_id)
SELECT student_id, offering_id FROM hist_resolved
 WHERE tname = 'Spring 2026' AND final_status <> 'Enrolled';
UPDATE enrollments
   SET status = (SELECT r.final_status FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id),
       grade  = (SELECT r.grade FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id)
 WHERE (student_id, offering_id) IN
       (SELECT student_id, offering_id FROM hist_resolved
         WHERE tname = 'Spring 2026' AND final_status <> 'Enrolled');

-- ===== Summer 2026 =====
INSERT INTO enrollments (student_id, offering_id)
SELECT student_id, offering_id FROM hist_resolved
 WHERE tname = 'Summer 2026' AND final_status <> 'Enrolled';
UPDATE enrollments
   SET status = (SELECT r.final_status FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id),
       grade  = (SELECT r.grade FROM hist_resolved r
                  WHERE r.student_id = enrollments.student_id AND r.offering_id = enrollments.offering_id)
 WHERE (student_id, offering_id) IN
       (SELECT student_id, offering_id FROM hist_resolved
         WHERE tname = 'Summer 2026' AND final_status <> 'Enrolled');

-- ===== Fall 2026: the withdrawn record first (frees its seat) =====
INSERT INTO enrollments (student_id, offering_id)
SELECT student_id, offering_id FROM hist_resolved
 WHERE tname = 'Fall 2026' AND final_status = 'Withdrawn';
UPDATE enrollments SET status = 'Withdrawn'
 WHERE (student_id, offering_id) IN
       (SELECT student_id, offering_id FROM hist_resolved
         WHERE tname = 'Fall 2026' AND final_status = 'Withdrawn');

-- ===== Fall 2026: current enrollments (stay Enrolled) =====
INSERT INTO enrollments (student_id, offering_id)
SELECT student_id, offering_id FROM hist_resolved
 WHERE tname = 'Fall 2026' AND final_status = 'Enrolled';

-- Past terms are over: close their offerings.
UPDATE offerings SET is_open = 0
 WHERE term_id IN (SELECT term_id FROM terms
                    WHERE name IN ('Fall 2025', 'Spring 2026', 'Summer 2026'));

DROP VIEW  hist_resolved;
DROP TABLE hist;
