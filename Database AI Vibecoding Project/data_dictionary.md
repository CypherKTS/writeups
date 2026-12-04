# University Enrollment Database: Data Dictionary

Source of truth: `schema.sql` (SQLite). `INTEGER PRIMARY KEY` columns are
SQLite row identifiers. “Nullable” means the column may be `NULL`.

## Tables and columns

### `grade_scale`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `grade` | TEXT | PK | Valid letter-grade code. |
| `grade_rank` | INTEGER | NOT NULL; UNIQUE | Must be greater than zero; used to compare grades. |
| `is_passing` | INTEGER | NOT NULL | Must be `0` or `1`. |

### `terms`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `term_id` | INTEGER | PK | Term identifier. |
| `name` | TEXT | NOT NULL; UNIQUE | Must not be blank. |
| `start_date` | TEXT | NOT NULL | Must match the `YYYY-MM-DD` digit pattern. |
| `end_date` | TEXT | NOT NULL | Must match the `YYYY-MM-DD` digit pattern and be later than `start_date`. |

### `instructors`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `instructor_id` | INTEGER | PK | Instructor identifier. |
| `first_name` | TEXT | NOT NULL | Must not be blank. |
| `last_name` | TEXT | NOT NULL | Must not be blank. |

### `advisors`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `instructor_id` | INTEGER | PK; FK → `instructors.instructor_id` | Advisor is a subtype of instructor. Deletion is restricted while referenced. |

### `students`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `student_id` | INTEGER | PK | Student identifier. |
| `student_number` | TEXT | NOT NULL; UNIQUE | Must not be blank. |
| `first_name` | TEXT | NOT NULL | Must not be blank. |
| `last_name` | TEXT | NOT NULL | Must not be blank. |
| `email` | TEXT | NOT NULL; UNIQUE, `NOCASE` | Must match the schema’s basic email `LIKE` pattern. Uniqueness is case-insensitive. |
| `advisor_id` | INTEGER | Nullable; FK → `advisors.instructor_id` | Zero or one current advisor. Deletion of a referenced advisor is restricted. |

### `courses`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `course_id` | INTEGER | PK | Course identifier. |
| `course_code` | TEXT | NOT NULL; UNIQUE | Must not be blank. |
| `title` | TEXT | NOT NULL | Must not be blank. |
| `credits_min` | INTEGER | NOT NULL | Must be greater than zero. |
| `credits_max` | INTEGER | NOT NULL | Must be greater than or equal to `credits_min`. |
| `prereq_text` | TEXT | Nullable | Original catalog prerequisite wording. |
| `prereq_review_note` | TEXT | Nullable | Catalog rules needing review or not fully represented structurally. |

### `prerequisite_option`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `option_id` | INTEGER | PK | Prerequisite-option identifier. |
| `course_id` | INTEGER | NOT NULL; FK → `courses.course_id` | Course that owns this prerequisite option. Deleting that course cascades to its options. |
| `group_no` | INTEGER | NOT NULL | Must be greater than zero. Options in one group are alternatives; separate groups are cumulative. |
| `req_course_id` | INTEGER | Nullable; FK → `courses.course_id` | Internal required course. A course cannot be its own internal prerequisite. Deletion of a referenced course is restricted. |
| `req_external_code` | TEXT | Nullable | Code for a prerequisite outside this course catalog; not a foreign key. |
| `min_grade` | TEXT | Nullable; FK → `grade_scale.grade` | Minimum grade, if specified. When `NULL`, prerequisite logic requires a passing completed grade. |

**Table-level checks:** Exactly one of `req_course_id` and `req_external_code`
must be non-NULL.

### `offerings`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `offering_id` | INTEGER | PK | Offering identifier. |
| `course_id` | INTEGER | NOT NULL; FK → `courses.course_id` | Course being offered. Deletion is restricted while referenced. |
| `term_id` | INTEGER | NOT NULL; FK → `terms.term_id` | Term for the offering. Deletion is restricted while referenced. |
| `instructor_id` | INTEGER | NOT NULL; FK → `instructors.instructor_id` | Assigned instructor. Deletion is restricted while referenced. |
| `section_code` | TEXT | NOT NULL | Must not be blank. |
| `capacity` | INTEGER | NOT NULL | Must be greater than zero. |
| `is_open` | INTEGER | NOT NULL; default `1` | Must be `0` or `1`. |

**Composite constraint:** `UNIQUE(course_id, term_id, section_code)`.

### `enrollments`

| Column | SQLite type | Key / nullability | Constraints and meaning |
|---|---|---|---|
| `enrollment_id` | INTEGER | PK | Enrollment identifier. |
| `student_id` | INTEGER | NOT NULL; FK → `students.student_id` | Student in the offering. Deletion is restricted while referenced. |
| `offering_id` | INTEGER | NOT NULL; FK → `offerings.offering_id` | Offering joined. Deletion is restricted while referenced. |
| `status` | TEXT | NOT NULL; default `Enrolled` | Must be `Enrolled`, `Completed`, or `Withdrawn`. |
| `grade` | TEXT | Nullable; FK → `grade_scale.grade` | Required when status is `Completed`; otherwise must be NULL. |
| `enrolled_at` | TEXT | NOT NULL; default `CURRENT_TIMESTAMP` | Time the enrollment row was created. |

**Composite constraint:** `UNIQUE(student_id, offering_id)`, allowing at most
one enrollment record for a given student-offering pair.

## Indexes and triggers

Indexes cover student advisors, offerings by course and term, prerequisite
groups by course, and enrollments by student or offering/status.

Enrollment triggers enforce additional rules:

- New enrollments must start as `Enrolled`; the offering must be open and have
  capacity, and the prerequisite check must pass.
- Duplicate student-offering records are rejected.
- Completed and withdrawn records cannot be reactivated or edited, and history
  records cannot be deleted.
- An enrollment cannot be moved to another student or offering.

SQLite foreign-key enforcement is enabled by `PRAGMA foreign_keys = ON` in the
schema and on each application database connection.
