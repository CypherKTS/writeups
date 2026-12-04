# Student Records & Course Enrollment System

**CPSC 33000 – Database Systems Group Project**

A web app built with Python, Flask, and SQLite that handles student profiles, faculty advisors, course offerings, seat limits, and multi-group prerequisites (`AND`/`OR`). Instead of relying solely on Python code to catch mistakes, the core business rules are enforced **directly inside the SQLite database** using constraints and triggers.

*Course data is based on the Lewis University CPSC undergraduate catalog (accessed Nov 2026). All students, instructors, terms, and enrollments are fictional.*

---

## Quick Start

**Tech stack:** Python 3.13 • Flask 3.1.3 • SQLite (`university.db`) • Hosted on Replit (port 5000)

* **On Replit:** Click **Run** (it starts the "Start application" workflow, which runs `python app.py`). The preview opens to the Students page with 12 pre-loaded students.
* **Locally:**

```bash
pip install flask
python app.py
```

Then open <http://localhost:5000>. *(If port 5000 is busy, for example on a Mac, run `PORT=5001 python app.py` instead. On Windows, `set PORT=5001` first.)*

**Resetting the database:** On first start, `university.db` builds itself from `schema.sql` and `sample_data.sql`, and your changes persist across restarts. For a fresh slate, stop the app, delete `university.db`, and restart. This permanently removes anything added during testing.

---

## What the App Does

* **Student records:** Create, search, sort, update, and delete students. If a student has enrollment history, the database blocks deletion.
* **Course enrollment & history:** Enroll students, mark classes complete with a grade, or withdraw. Database triggers block duplicate sign-ups, closed sections, full classes, and unmet prerequisites. The app also shows an eligibility check explaining which prerequisite groups are met.
* **Faculty advisors:** Assign, change, or remove advisors. Only instructors listed in the `advisors` table can be assigned.

---

## Team & AI Workflow

We split the work across both human team members and AI tools so no single model wrote and approved its own work unchecked:

| Role | Who | What they did |
| --- | --- | --- |
| **Director** | Project lead | Set direction, made final architecture and scope decisions, coordinated tasks, owned validation and sign-off |
| **Support** | Fellow group member | Collaborated on deliverables, reviewed documentation, helped run verification tests |
| **Co-Project Manager** | Gemini | Organized milestones, structured scripts and summaries, tracked deliverables against the requirements |
| **Code Editor** | Claude Code | Drafted and iterated on the Python routes, SQL schema, triggers, and query files |
| **Code Tester** | ChatGPT | Audited SQL logic, challenged assumptions, and brainstormed edge cases |

*We also used Replit's built-in Agent to review the code, run the live environment, and generate an ER diagram from the final schema.*

### How we validated AI output

We treated every AI suggestion as a draft. Queries, triggers, and constraints were tested against the live SQLite database and the web UI, covering edge cases such as full sections, grade boundaries, and error messages.

For example, Replit's generated ER diagram left out composite unique constraints (like preventing duplicate student-offering pairs) and some check rules. We cross-checked it against `schema.sql` and noted the missing constraints in text next to the diagram.

Transcripts are included in the submission package.

---

## Under the Hood: Database & SQL

### 1. Schema (`schema.sql`, 9 tables)

* `students`, `instructors`, `terms`, `courses`, `offerings`, `enrollments`: the core academic entities and registration records.
* `advisors`: a subtype of `instructors` that guarantees a student's advisor actually advises.
* `grade_scale`: numeric ranks for letter grades (including `+` and `-`), so SQL compares grades correctly (`C` > `C-`) instead of sorting them alphabetically as text.
* `prerequisite_option`: models prerequisite trees. Rows sharing a `group_no` are **OR** options; different groups are **AND** requirements.

**Safeguards:** foreign keys use `ON DELETE RESTRICT`; `UNIQUE` and `CHECK` constraints; 4 triggers validate new enrollments (duplicate, starting status, open offering, capacity, prerequisites) and lock `Completed` and `Withdrawn` records. Every connection runs `PRAGMA foreign_keys = ON`, and the app uses parameterized SQL.

### 2. Normalization & seed data (`sample_data.sql`)

* **Normalization:** Walked the model from unnormalized form through **1NF, 2NF, and 3NF** to remove redundancy and update anomalies (included with a data dictionary in the submission package).
* **Seed data:** 51 CPSC courses, 88 prerequisite options, 5 terms, 5 instructors (3 advisors), 12 students, 14 offerings, and 39 enrollments, built to include a full section, a closed section, an advisor with no students, and grade-boundary cases.

### 3. Six core queries (`queries.sql`)

Run them with `sqlite3 university.db < queries.sql`. The literals in the file (such as `'S1001'` or `'CPSC 24500'`) are sample values you can change.

1. **Search & sort:** Filters students by name and sorts by last then first name.
2. **Advisor `LEFT JOIN`:** Lists all students with their advisor, keeping unadvised students as "No advisor".
3. **Five-table roster:** Student roster for CPSC 24500, Fall 2026, section 01.
4. **Course history:** A student's courses, terms, sections, statuses, and grades.
5. **Open seat counter:** Enrolled count and seats left per offering. The `Enrolled` filter is in the `LEFT JOIN ... ON` clause (not `WHERE`) so empty sections still appear with 0 enrolled.
6. **Prerequisite checker:** Evaluates each prerequisite group using grade ranks and returns `ELIGIBLE` or `NOT ELIGIBLE`.

---

## Testing & Verification

* **18-step test protocol:** Covers create, update, delete, advisor, and enrollment flows. One step first failed because the test student had already been withdrawn; we retested with a different student, it passed, and both runs are logged.
* **5 core verification checks:**
  1. Valid enrollment succeeds; enrolling in a full section is blocked.
  2. Duplicate enrollment in the same section is rejected.
  3. Grade boundary: `D` passes prerequisite checks; `F` fails.
  4. Foreign keys block deleting a student with enrollments and inserting an enrollment for a nonexistent student.
  5. Data persists across app restarts.

---

## Scope & Known Limitations

* Where the catalog states no minimum grade, any passing grade (`D` or higher) satisfies the prerequisite. The scale has no `D-`. We would confirm this with the instructor.
* Out-of-department prerequisites (`MATH`, `DATA`, `ECEN`, `INSY`) are stored but can never be satisfied in this CPSC-only prototype.
* Concurrent enrollment and user login or roles are out of scope.

---

*Educational project. Course catalog information belongs to Lewis University.*
