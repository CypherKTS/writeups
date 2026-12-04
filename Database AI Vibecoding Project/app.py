"""
CPSC 33000 Student Records and Course Enrollment - Flask + SQLite

Run:   pip install flask   (already present on Replit)   then   python app.py
Files: schema.sql + sample_data.sql must sit next to this file.
       On first run the database (university.db) is created from them.
       Delete university.db to rebuild it from scratch.

Every user-provided value reaches SQL through sqlite3 parameters (? or :name).
The only text inserted into SQL with an f-string is ORDER BY column/direction,
and those come from fixed whitelists (SORT_COLUMNS), never from user text.
"""
import os
import sqlite3

from flask import Flask, flash, g, redirect, render_template, request, url_for
from jinja2 import DictLoader

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.environ.get("DB_PATH", os.path.join(BASE_DIR, "university.db"))

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY", "dev-only-secret")


# ----------------------------------------------------------------------
# Database helpers
# ----------------------------------------------------------------------
def init_db():
    """Create the database from schema.sql + sample_data.sql if it does not exist."""
    if os.path.exists(DB_PATH):
        return
    tmp_path = DB_PATH + ".building"
    if os.path.exists(tmp_path):
        os.remove(tmp_path)
    conn = sqlite3.connect(tmp_path)
    try:
        for name in ("schema.sql", "sample_data.sql"):
            with open(os.path.join(BASE_DIR, name), encoding="utf-8") as f:
                conn.executescript(f.read())
        conn.commit()
    finally:
        conn.close()
    os.replace(tmp_path, DB_PATH)  # only appears under the real name if fully built


def get_db():
    if "db" not in g:
        g.db = sqlite3.connect(DB_PATH)
        g.db.row_factory = sqlite3.Row
        g.db.execute("PRAGMA foreign_keys = ON")  # SQLite needs this on EVERY connection
    return g.db


@app.teardown_appcontext
def close_db(_exc):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def friendly_error(exc):
    """Turn a database error into a message a user can understand."""
    msg = str(exc)
    known = [
        ("students.student_number", "That student number is already in use."),
        ("students.email", "That email is already in use."),
        ("enrollments.student_id, enrollments.offering_id", "Duplicate enrollment: this student already has a record for that offering."),
        ("CHECK constraint failed: email", "Please enter a valid email address."),
        ("CHECK constraint failed", "A value was not allowed by a database rule."),
        ("NOT NULL constraint failed", "A required field is missing."),
        ("FOREIGN KEY constraint failed", "That record refers to something that does not exist, or is still referenced by other records."),
    ]
    for needle, text in known:
        if needle in msg:
            return text
    return msg  # trigger messages (e.g. "Offering is full") are already readable


# ----------------------------------------------------------------------
# SQL used by several pages
# ----------------------------------------------------------------------
OFFERINGS_SQL = """
SELECT o.offering_id, c.course_code, c.title, t.name AS term, o.section_code,
       o.capacity, o.is_open,
       COUNT(e.enrollment_id)              AS enrolled_count,
       o.capacity - COUNT(e.enrollment_id) AS seats_available,
       i.first_name || ' ' || i.last_name  AS instructor
  FROM offerings o
  JOIN courses     c ON c.course_id     = o.course_id
  JOIN terms       t ON t.term_id       = o.term_id
  JOIN instructors i ON i.instructor_id = o.instructor_id
  LEFT JOIN enrollments e ON e.offering_id = o.offering_id AND e.status = 'Enrolled'
 GROUP BY o.offering_id, c.course_code, c.title, t.name, t.start_date, o.section_code,
          o.capacity, o.is_open, i.first_name, i.last_name
 ORDER BY t.start_date, c.course_code, o.section_code
"""

HISTORY_SQL = """
SELECT e.enrollment_id, c.course_code, c.title, t.name AS term, o.section_code,
       e.status, e.grade, i.first_name || ' ' || i.last_name AS instructor
  FROM enrollments e
  JOIN offerings   o ON o.offering_id   = e.offering_id
  JOIN courses     c ON c.course_id     = o.course_id
  JOIN terms       t ON t.term_id       = o.term_id
  JOIN instructors i ON i.instructor_id = o.instructor_id
 WHERE e.student_id = ?
 ORDER BY t.start_date, c.course_code
"""

# Prerequisite detail: one row per prerequisite option, with the student's best
# completed grade for that required course and whether it satisfies the option.
# Grades are compared by grade_scale.grade_rank, never as text.
ELIGIBILITY_SQL = """
WITH best AS (
    SELECT po.option_id,
           (SELECT e.grade
              FROM enrollments e
              JOIN offerings   o ON o.offering_id = e.offering_id
              JOIN grade_scale g ON g.grade       = e.grade
             WHERE e.student_id = :student_id
               AND e.status     = 'Completed'
               AND o.course_id  = po.req_course_id
             ORDER BY g.grade_rank DESC
             LIMIT 1) AS best_grade
      FROM prerequisite_option po
     WHERE po.course_id = :course_id
)
SELECT po.group_no,
       COALESCE(rc.course_code, po.req_external_code) AS required_course,
       (po.req_course_id IS NULL)                     AS is_external,
       po.min_grade,
       b.best_grade,
       CASE
         WHEN b.best_grade IS NULL THEN 0
         WHEN po.min_grade IS NULL THEN
              (SELECT is_passing FROM grade_scale WHERE grade = b.best_grade)
         ELSE (SELECT bg.grade_rank >= mg.grade_rank
                 FROM grade_scale bg, grade_scale mg
                WHERE bg.grade = b.best_grade AND mg.grade = po.min_grade)
       END AS satisfied
  FROM prerequisite_option po
  JOIN best b ON b.option_id = po.option_id
  LEFT JOIN courses rc ON rc.course_id = po.req_course_id
 WHERE po.course_id = :course_id
 ORDER BY po.group_no, po.option_id
"""


def check_eligibility(db, student_id, course_id):
    """Same-group options are OR; different groups are AND."""
    rows = db.execute(ELIGIBILITY_SQL, {"student_id": student_id, "course_id": course_id}).fetchall()
    groups = {}
    for r in rows:
        groups.setdefault(r["group_no"], []).append(dict(r))
    result = []
    for group_no in sorted(groups):
        options = groups[group_no]
        result.append({
            "group_no": group_no,
            "options": options,
            "satisfied": any(o["satisfied"] for o in options),
        })
    return {
        "eligible": all(g["satisfied"] for g in result),  # no groups -> True
        "has_prereqs": bool(result),
        "groups": result,
    }


def unmet_summary(elig):
    parts = []
    for g in elig["groups"]:
        if not g["satisfied"]:
            parts.append(" or ".join(o["required_course"] for o in g["options"]))
    return "; ".join(parts)


# ----------------------------------------------------------------------
# Feature 1: student records
# ----------------------------------------------------------------------
SORT_COLUMNS = {
    "number": "s.student_number",
    "last": "s.last_name",
    "first": "s.first_name",
    "email": "s.email",
    "advisor": "i.last_name",
}


@app.route("/")
def home():
    return redirect(url_for("students"))


@app.get("/students")
def students():
    db = get_db()
    q = request.args.get("q", "").strip()
    sort = request.args.get("sort", "last")
    direction = "DESC" if request.args.get("dir") == "desc" else "ASC"
    sort_col = SORT_COLUMNS.get(sort, SORT_COLUMNS["last"])  # whitelist, never user text
    sort = sort if sort in SORT_COLUMNS else "last"
    sql = f"""
        SELECT s.student_id, s.student_number, s.first_name, s.last_name, s.email,
               i.first_name AS advisor_first, i.last_name AS advisor_last,
               (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id) AS enrollment_count
          FROM students s
          LEFT JOIN instructors i ON i.instructor_id = s.advisor_id
         WHERE (:q = '' OR s.first_name LIKE :like OR s.last_name LIKE :like
                OR s.student_number LIKE :like OR s.email LIKE :like
                OR (s.first_name || ' ' || s.last_name) LIKE :like)
         ORDER BY {sort_col} {direction}, s.last_name, s.first_name
    """
    rows = db.execute(sql, {"q": q, "like": f"%{q}%"}).fetchall()
    advisors_list = db.execute(
        "SELECT i.instructor_id, i.first_name, i.last_name FROM advisors a "
        "JOIN instructors i ON i.instructor_id = a.instructor_id ORDER BY i.last_name"
    ).fetchall()
    return render_template("students.html", students=rows, q=q, sort=sort,
                           direction=direction.lower(), advisors=advisors_list)


def read_student_form():
    f = request.form
    advisor = f.get("advisor_id", "").strip()
    return {
        "student_number": f.get("student_number", "").strip(),
        "first_name": f.get("first_name", "").strip(),
        "last_name": f.get("last_name", "").strip(),
        "email": f.get("email", "").strip(),
        "advisor_id": int(advisor) if advisor.isdigit() else None,
    }


@app.post("/students")
def create_student():
    db = get_db()
    data = read_student_form()
    missing = [k.replace("_", " ") for k in ("student_number", "first_name", "last_name", "email") if not data[k]]
    if missing:
        flash("Not saved. Required: " + ", ".join(missing) + ".", "error")
        return redirect(url_for("students"))
    try:
        cur = db.execute(
            "INSERT INTO students (student_number, first_name, last_name, email, advisor_id) "
            "VALUES (:student_number, :first_name, :last_name, :email, :advisor_id)", data)
        db.commit()
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Not saved: " + friendly_error(exc), "error")
        return redirect(url_for("students"))
    flash(f"Student {data['student_number']} saved.", "ok")
    return redirect(url_for("student_detail", sid=cur.lastrowid))


@app.get("/students/<int:sid>")
def student_detail(sid):
    db = get_db()
    student = db.execute(
        "SELECT s.*, i.first_name AS advisor_first, i.last_name AS advisor_last "
        "FROM students s LEFT JOIN instructors i ON i.instructor_id = s.advisor_id "
        "WHERE s.student_id = ?", (sid,)).fetchone()
    if student is None:
        flash("Student not found.", "error")
        return redirect(url_for("students"))
    history = db.execute(HISTORY_SQL, (sid,)).fetchall()
    advisors_list = db.execute(
        "SELECT i.instructor_id, i.first_name, i.last_name FROM advisors a "
        "JOIN instructors i ON i.instructor_id = a.instructor_id ORDER BY i.last_name").fetchall()
    offerings_list = db.execute(OFFERINGS_SQL).fetchall()
    courses_list = db.execute("SELECT course_id, course_code, title FROM courses ORDER BY course_code").fetchall()
    grades = db.execute("SELECT grade FROM grade_scale ORDER BY grade_rank DESC").fetchall()

    # Prerequisite check for a selected course (?course_id=) or for an offering (?offering_id=)
    elig, checked_course = None, None
    course_id = request.args.get("course_id", type=int)
    offering_id = request.args.get("offering_id", type=int)
    if offering_id and not course_id:
        row = db.execute("SELECT course_id FROM offerings WHERE offering_id = ?", (offering_id,)).fetchone()
        course_id = row["course_id"] if row else None
    if course_id:
        checked_course = db.execute("SELECT * FROM courses WHERE course_id = ?", (course_id,)).fetchone()
        if checked_course:
            elig = check_eligibility(db, sid, course_id)

    return render_template("student.html", s=student, history=history, advisors=advisors_list,
                           offerings=offerings_list, courses=courses_list, grades=grades,
                           elig=elig, checked_course=checked_course,
                           sel_offering=offering_id, sel_course=course_id)


@app.post("/students/<int:sid>/update")
def update_student(sid):
    db = get_db()
    data = read_student_form()
    data["student_id"] = sid
    missing = [k.replace("_", " ") for k in ("student_number", "first_name", "last_name", "email") if not data[k]]
    if missing:
        flash("Not updated. Required: " + ", ".join(missing) + ".", "error")
        return redirect(url_for("student_detail", sid=sid))
    try:
        db.execute(
            "UPDATE students SET student_number = :student_number, first_name = :first_name, "
            "last_name = :last_name, email = :email WHERE student_id = :student_id", data)
        db.commit()
        flash("Student updated.", "ok")
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Not updated: " + friendly_error(exc), "error")
    return redirect(url_for("student_detail", sid=sid))


@app.post("/students/<int:sid>/delete")
def delete_student(sid):
    db = get_db()
    count = db.execute("SELECT COUNT(*) FROM enrollments WHERE student_id = ?", (sid,)).fetchone()[0]
    if count:
        flash(f"Cannot delete: this student has {count} enrollment record(s). Records with history are kept.", "error")
        return redirect(url_for("student_detail", sid=sid))
    try:
        db.execute("DELETE FROM students WHERE student_id = ?", (sid,))  # FK RESTRICT is the backstop
        db.commit()
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Cannot delete: " + friendly_error(exc), "error")
        return redirect(url_for("student_detail", sid=sid))
    flash("Student deleted.", "ok")
    return redirect(url_for("students"))


# ----------------------------------------------------------------------
# Feature 3: advisor assignment
# ----------------------------------------------------------------------
@app.post("/students/<int:sid>/advisor")
def set_advisor(sid):
    db = get_db()
    raw = request.form.get("advisor_id", "").strip()
    advisor_id = int(raw) if raw.isdigit() else None  # blank = remove advisor
    try:
        db.execute("UPDATE students SET advisor_id = ? WHERE student_id = ?", (advisor_id, sid))
        db.commit()
        flash("Advisor removed." if advisor_id is None else "Advisor saved.", "ok")
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Advisor not changed: choose an instructor who serves as an advisor." if "FOREIGN KEY" in str(exc)
              else "Advisor not changed: " + friendly_error(exc), "error")
    return redirect(url_for("student_detail", sid=sid))


@app.get("/advisors")
def advisors():
    db = get_db()
    rows = db.execute("""
        SELECT i.instructor_id, i.first_name AS adv_first, i.last_name AS adv_last,
               s.student_id, s.student_number, s.first_name, s.last_name, s.email
          FROM advisors a
          JOIN instructors i ON i.instructor_id = a.instructor_id
          LEFT JOIN students s ON s.advisor_id = a.instructor_id
         ORDER BY i.last_name, s.last_name, s.first_name""").fetchall()
    grouped = {}
    for r in rows:
        entry = grouped.setdefault(r["instructor_id"], {
            "name": f"{r['adv_first']} {r['adv_last']}", "students": []})
        if r["student_id"] is not None:
            entry["students"].append(r)
    return render_template("advisors.html", advisors=list(grouped.values()))


# ----------------------------------------------------------------------
# Feature 2: enrollment and course history
# ----------------------------------------------------------------------
@app.post("/students/<int:sid>/enroll")
def enroll(sid):
    db = get_db()
    offering_id = request.form.get("offering_id", type=int)
    back = redirect(url_for("student_detail", sid=sid))
    if not offering_id:
        flash("Choose an offering.", "error")
        return back
    offering = db.execute(
        "SELECT o.offering_id, o.course_id, o.capacity, o.is_open, c.course_code, t.name AS term, o.section_code "
        "FROM offerings o JOIN courses c ON c.course_id = o.course_id JOIN terms t ON t.term_id = o.term_id "
        "WHERE o.offering_id = ?", (offering_id,)).fetchone()
    if offering is None:
        flash("That offering does not exist.", "error")
        return back
    label = f"{offering['course_code']} {offering['term']} section {offering['section_code']}"

    # Friendly pre-checks (the database triggers enforce the same rules as a backstop).
    existing = db.execute("SELECT status FROM enrollments WHERE student_id = ? AND offering_id = ?",
                          (sid, offering_id)).fetchone()
    if existing:
        flash(f"Rejected: duplicate enrollment. This student already has a record for {label} (status: {existing['status']}).", "error")
        return back
    if not offering["is_open"]:
        flash(f"Rejected: {label} is not open for enrollment.", "error")
        return back
    elig = check_eligibility(db, sid, offering["course_id"])
    if not elig["eligible"]:
        flash(f"Rejected: prerequisites not met for {offering['course_code']}. Missing: {unmet_summary(elig)}.", "error")
        return back
    enrolled = db.execute("SELECT COUNT(*) FROM enrollments WHERE offering_id = ? AND status = 'Enrolled'",
                          (offering_id,)).fetchone()[0]
    if enrolled >= offering["capacity"]:
        flash(f"Rejected: {label} is full ({enrolled}/{offering['capacity']}).", "error")
        return back
    try:
        db.execute("INSERT INTO enrollments (student_id, offering_id) VALUES (?, ?)", (sid, offering_id))
        db.commit()
        flash(f"Enrolled in {label}.", "ok")
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Rejected: " + friendly_error(exc), "error")
    return back


def _enrollment_student(db, eid):
    row = db.execute("SELECT student_id, status FROM enrollments WHERE enrollment_id = ?", (eid,)).fetchone()
    return row


@app.post("/enrollments/<int:eid>/complete")
def complete_enrollment(eid):
    db = get_db()
    row = _enrollment_student(db, eid)
    if row is None:
        flash("Enrollment not found.", "error")
        return redirect(url_for("students"))
    back = redirect(url_for("student_detail", sid=row["student_id"]))
    grade = request.form.get("grade", "").strip()
    if not grade:
        flash("Choose a letter grade to record completion.", "error")
        return back
    try:
        cur = db.execute("UPDATE enrollments SET status = 'Completed', grade = ? "
                         "WHERE enrollment_id = ? AND status = 'Enrolled'", (grade, eid))
        db.commit()
        flash("Marked Completed with grade " + grade + "." if cur.rowcount
              else f"Not changed: record is already {row['status']} (history cannot be reactivated or edited).",
              "ok" if cur.rowcount else "error")
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Not saved: " + ("that is not a valid letter grade." if "FOREIGN KEY" in str(exc) else friendly_error(exc)), "error")
    return back


@app.post("/enrollments/<int:eid>/withdraw")
def withdraw_enrollment(eid):
    db = get_db()
    row = _enrollment_student(db, eid)
    if row is None:
        flash("Enrollment not found.", "error")
        return redirect(url_for("students"))
    back = redirect(url_for("student_detail", sid=row["student_id"]))
    try:
        cur = db.execute("UPDATE enrollments SET status = 'Withdrawn', grade = NULL "
                         "WHERE enrollment_id = ? AND status = 'Enrolled'", (eid,))
        db.commit()
        flash("Withdrawn. The seat is now free." if cur.rowcount
              else f"Not changed: record is already {row['status']} (history cannot be reactivated or edited).",
              "ok" if cur.rowcount else "error")
    except sqlite3.IntegrityError as exc:
        db.rollback()
        flash("Not changed: " + friendly_error(exc), "error")
    return back


@app.get("/offerings")
def offerings():
    rows = get_db().execute(OFFERINGS_SQL).fetchall()
    return render_template("offerings.html", offerings=rows)


@app.get("/offerings/<int:oid>")
def offering_roster(oid):
    db = get_db()
    off = db.execute("""
        SELECT o.offering_id, c.course_code, c.title, t.name AS term, o.section_code,
               o.capacity, o.is_open, i.first_name || ' ' || i.last_name AS instructor,
               (SELECT COUNT(*) FROM enrollments e WHERE e.offering_id = o.offering_id AND e.status = 'Enrolled') AS enrolled_count
          FROM offerings o
          JOIN courses c ON c.course_id = o.course_id
          JOIN terms t ON t.term_id = o.term_id
          JOIN instructors i ON i.instructor_id = o.instructor_id
         WHERE o.offering_id = ?""", (oid,)).fetchone()
    if off is None:
        flash("Offering not found.", "error")
        return redirect(url_for("offerings"))
    roster = db.execute("""
        SELECT s.student_id, s.student_number, s.first_name, s.last_name, s.email, e.status, e.grade
          FROM enrollments e JOIN students s ON s.student_id = e.student_id
         WHERE e.offering_id = ? ORDER BY s.last_name, s.first_name""", (oid,)).fetchall()
    return render_template("roster.html", o=off, roster=roster)


# ----------------------------------------------------------------------
# Templates (kept in this file so the project is a single Python file + 2 SQL files)
# ----------------------------------------------------------------------
BASE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{% block title %}Student Records{% endblock %}</title>
<style>
 body{font-family:system-ui,Arial,sans-serif;margin:0;color:#1d2433;background:#f5f6f8}
 nav{background:#1f3a5f;color:#fff;padding:10px 20px;display:flex;gap:18px;align-items:center}
 nav a{color:#fff;text-decoration:none;font-weight:600} nav strong{margin-right:12px}
 main{max-width:1100px;margin:20px auto;padding:0 16px}
 h1{font-size:1.4rem} h2{font-size:1.1rem;margin-top:26px}
 table{border-collapse:collapse;width:100%;background:#fff;margin:8px 0}
 th,td{border:1px solid #d5d9e0;padding:6px 9px;text-align:left;font-size:.92rem}
 th{background:#e8ecf3}
 .card{background:#fff;border:1px solid #d5d9e0;border-radius:6px;padding:12px 16px;margin:12px 0}
 form.inline{display:inline} label{display:inline-block;margin:4px 10px 4px 0;font-size:.9rem}
 input,select,button{font:inherit;padding:5px 8px} button{cursor:pointer}
 .msg{padding:9px 14px;border-radius:6px;margin:8px 0;font-weight:600}
 .ok{background:#dff3e3;border:1px solid #7cc58a} .error{background:#fde3e1;border:1px solid #e08a84}
 .yes{color:#17713a;font-weight:700} .no{color:#b3261e;font-weight:700} .muted{color:#667085;font-size:.85rem}
 .danger{background:#b3261e;color:#fff;border:0;border-radius:4px}
 footer{max-width:1100px;margin:30px auto;padding:0 16px;color:#667085;font-size:.8rem}
</style></head><body>
<nav><strong>CPSC 33000 Records</strong>
 <a href="{{ url_for('students') }}">Students</a>
 <a href="{{ url_for('offerings') }}">Offerings</a>
 <a href="{{ url_for('advisors') }}">Advisors</a></nav>
<main>
{% with msgs = get_flashed_messages(with_categories=true) %}
  {% for cat, m in msgs %}<div class="msg {{ cat }}">{{ m }}</div>{% endfor %}
{% endwith %}
{% block body %}{% endblock %}
</main>
<footer>Course codes, titles, credits and prerequisites: Lewis University 2026 Undergraduate Catalog (CPSC), accessed 2026-11-16.
Terms, sections, instructors, students, grades and enrollments are fictional sample data, not Lewis's actual schedule.</footer>
</body></html>"""

STUDENTS = """{% extends "base.html" %}
{% block body %}
<h1>Students</h1>
<div class="card">
 <form method="get">
  <label>Search name, number or email <input name="q" value="{{ q }}"></label>
  <label>Sort by
   <select name="sort">
    {% for key, text in [('last','Last name'),('first','First name'),('number','Student number'),('email','Email'),('advisor','Advisor')] %}
    <option value="{{ key }}" {{ 'selected' if sort == key }}>{{ text }}</option>{% endfor %}
   </select></label>
  <label><select name="dir"><option value="asc" {{ 'selected' if direction=='asc' }}>Ascending</option>
   <option value="desc" {{ 'selected' if direction=='desc' }}>Descending</option></select></label>
  <button>Search</button> <a href="{{ url_for('students') }}">Clear</a>
 </form>
</div>
<table>
 <tr><th>Number</th><th>Name</th><th>Email</th><th>Current advisor</th><th>Enrollment records</th><th></th></tr>
 {% for s in students %}
 <tr><td>{{ s.student_number }}</td><td>{{ s.last_name }}, {{ s.first_name }}</td><td>{{ s.email }}</td>
  <td>{% if s.advisor_last %}{{ s.advisor_first }} {{ s.advisor_last }}{% else %}<span class="muted">No advisor</span>{% endif %}</td>
  <td>{{ s.enrollment_count }}</td>
  <td><a href="{{ url_for('student_detail', sid=s.student_id) }}">Open</a></td></tr>
 {% else %}<tr><td colspan="6">No students match.</td></tr>{% endfor %}
</table>
<h2>Create student</h2>
<div class="card">
 <form method="post" action="{{ url_for('create_student') }}">
  <label>Student number <input name="student_number" required></label>
  <label>First name <input name="first_name" required></label>
  <label>Last name <input name="last_name" required></label>
  <label>Email <input name="email" type="email" required></label>
  <label>Advisor (optional) <select name="advisor_id"><option value="">No advisor</option>
   {% for a in advisors %}<option value="{{ a.instructor_id }}">{{ a.first_name }} {{ a.last_name }}</option>{% endfor %}</select></label>
  <button>Save student</button>
 </form>
</div>
{% endblock %}"""

STUDENT = """{% extends "base.html" %}
{% block body %}
<p><a href="{{ url_for('students') }}">&larr; All students</a></p>
<h1>{{ s.first_name }} {{ s.last_name }} <span class="muted">({{ s.student_number }})</span></h1>

<div class="card">
 <h2 style="margin-top:0">Student record</h2>
 <form method="post" action="{{ url_for('update_student', sid=s.student_id) }}">
  <label>Student number <input name="student_number" value="{{ s.student_number }}" required></label>
  <label>First name <input name="first_name" value="{{ s.first_name }}" required></label>
  <label>Last name <input name="last_name" value="{{ s.last_name }}" required></label>
  <label>Email <input name="email" type="email" value="{{ s.email }}" required></label>
  <button>Update</button>
 </form>
 <form method="post" action="{{ url_for('delete_student', sid=s.student_id) }}" class="inline"
       onsubmit="return confirm('Delete this student? (Only allowed when there are no enrollment records.)');">
  <button class="danger">Delete student</button>
 </form>
</div>

<div class="card">
 <h2 style="margin-top:0">Advisor</h2>
 <p>Current advisor:
  {% if s.advisor_last %}<strong>{{ s.advisor_first }} {{ s.advisor_last }}</strong>{% else %}<span class="muted">none</span>{% endif %}</p>
 <form method="post" action="{{ url_for('set_advisor', sid=s.student_id) }}">
  <label>Assign / change <select name="advisor_id"><option value="">No advisor (remove)</option>
   {% for a in advisors %}<option value="{{ a.instructor_id }}" {{ 'selected' if a.instructor_id == s.advisor_id }}>{{ a.first_name }} {{ a.last_name }}</option>{% endfor %}
  </select></label>
  <button>Save advisor</button>
 </form>
</div>

<h2>Course History</h2>
<table>
 <tr><th>Course</th><th>Title</th><th>Term</th><th>Section</th><th>Instructor</th><th>Status</th><th>Grade</th><th>Actions</th></tr>
 {% for h in history %}
 <tr><td>{{ h.course_code }}</td><td>{{ h.title }}</td><td>{{ h.term }}</td><td>{{ h.section_code }}</td><td>{{ h.instructor }}</td>
  <td>{{ h.status }}</td><td>{{ h.grade or '' }}</td>
  <td>{% if h.status == 'Enrolled' %}
   <form method="post" action="{{ url_for('complete_enrollment', eid=h.enrollment_id) }}" class="inline">
    <select name="grade"><option value="">Grade...</option>{% for g in grades %}<option>{{ g.grade }}</option>{% endfor %}</select>
    <button>Complete</button></form>
   <form method="post" action="{{ url_for('withdraw_enrollment', eid=h.enrollment_id) }}" class="inline"><button>Withdraw</button></form>
   {% else %}<span class="muted">history (locked)</span>{% endif %}</td></tr>
 {% else %}<tr><td colspan="8">No enrollment records.</td></tr>{% endfor %}
</table>

<h2>Check prerequisites</h2>
<div class="card">
 <form method="get">
  <label>Course <select name="course_id">
   {% for c in courses %}<option value="{{ c.course_id }}" {{ 'selected' if c.course_id == sel_course }}>{{ c.course_code }} - {{ c.title }}</option>{% endfor %}
  </select></label>
  <button>Check eligibility</button>
 </form>
 {% if elig is not none %}
  <h3>{{ checked_course.course_code }} - {{ checked_course.title }}:
   {% if elig.eligible %}<span class="yes">ELIGIBLE</span>{% else %}<span class="no">NOT ELIGIBLE</span>{% endif %}</h3>
  {% if checked_course.prereq_text %}<p class="muted">Catalog wording: {{ checked_course.prereq_text }}</p>{% endif %}
  {% if checked_course.prereq_review_note %}<p class="muted">Note: {{ checked_course.prereq_review_note }}</p>{% endif %}
  {% if not elig.has_prereqs %}<p>No course prerequisites are listed for this course.</p>{% endif %}
  {% if elig.has_prereqs %}
  <p class="muted">Every requirement group must be met (AND). Within a group, any one option is enough (OR).</p>
  <table><tr><th>Group</th><th>Option</th><th>Minimum grade</th><th>Student's best grade</th><th>Met?</th></tr>
  {% for g in elig.groups %}{% for o in g.options %}
   <tr><td>{{ g.group_no }}</td>
    <td>{{ o.required_course }}{% if o.is_external %} <span class="muted">(outside CPSC, no record here)</span>{% endif %}</td>
    <td>{{ o.min_grade or 'none stated (any passing grade)' }}</td><td>{{ o.best_grade or '-' }}</td>
    <td>{% if o.satisfied %}<span class="yes">Yes</span>{% else %}<span class="no">No</span>{% endif %}</td></tr>
  {% endfor %}{% endfor %}</table>
  {% endif %}
 {% endif %}
</div>

<h2>Enroll in an offering</h2>
<div class="card">
 <p class="muted">Enrollment is rejected if the student already has a record for the offering, the offering is closed,
  prerequisites are not met, or it is full.</p>
 <form method="post" action="{{ url_for('enroll', sid=s.student_id) }}">
  <label>Offering <select name="offering_id">
   {% for o in offerings %}<option value="{{ o.offering_id }}" {{ 'selected' if o.offering_id == sel_offering }}>
    {{ o.course_code }} | {{ o.term }} | sec {{ o.section_code }} | {{ o.enrolled_count }}/{{ o.capacity }}{{ ' | CLOSED' if not o.is_open }}</option>{% endfor %}
  </select></label>
  <button>Enroll</button>
 </form>
</div>
{% endblock %}"""

OFFERINGS = """{% extends "base.html" %}
{% block body %}
<h1>Offerings</h1>
<p class="muted">Seats count only students currently Enrolled; Completed and Withdrawn records do not occupy seats.</p>
<table>
 <tr><th>Course</th><th>Title</th><th>Term</th><th>Sec</th><th>Instructor</th><th>Capacity</th><th>Enrolled</th><th>Seats available</th><th>Status</th><th></th></tr>
 {% for o in offerings %}
 <tr><td>{{ o.course_code }}</td><td>{{ o.title }}</td><td>{{ o.term }}</td><td>{{ o.section_code }}</td><td>{{ o.instructor }}</td>
  <td>{{ o.capacity }}</td><td>{{ o.enrolled_count }}</td><td>{{ o.seats_available }}</td>
  <td>{{ 'Open' if o.is_open else 'Closed' }}</td>
  <td><a href="{{ url_for('offering_roster', oid=o.offering_id) }}">Roster</a></td></tr>
 {% endfor %}
</table>
{% endblock %}"""

ROSTER = """{% extends "base.html" %}
{% block body %}
<p><a href="{{ url_for('offerings') }}">&larr; All offerings</a></p>
<h1>{{ o.course_code }} - {{ o.title }}</h1>
<p>{{ o.term }}, section {{ o.section_code }} &middot; Instructor {{ o.instructor }} &middot;
 {{ o.enrolled_count }}/{{ o.capacity }} seats used &middot; {{ 'Open' if o.is_open else 'Closed' }} for enrollment</p>
<table>
 <tr><th>Number</th><th>Name</th><th>Email</th><th>Status</th><th>Grade</th></tr>
 {% for r in roster %}
 <tr><td>{{ r.student_number }}</td>
  <td><a href="{{ url_for('student_detail', sid=r.student_id) }}">{{ r.last_name }}, {{ r.first_name }}</a></td>
  <td>{{ r.email }}</td><td>{{ r.status }}</td><td>{{ r.grade or '' }}</td></tr>
 {% else %}<tr><td colspan="5">No enrollment records for this offering.</td></tr>{% endfor %}
</table>
{% endblock %}"""

ADVISORS = """{% extends "base.html" %}
{% block body %}
<h1>Advisors and their students</h1>
{% for a in advisors %}
<div class="card">
 <h2 style="margin-top:0">{{ a.name }} <span class="muted">({{ a.students|length }} student{{ '' if a.students|length == 1 else 's' }})</span></h2>
 {% if a.students %}
 <table><tr><th>Number</th><th>Name</th><th>Email</th></tr>
  {% for s in a.students %}<tr><td>{{ s.student_number }}</td>
   <td><a href="{{ url_for('student_detail', sid=s.student_id) }}">{{ s.last_name }}, {{ s.first_name }}</a></td>
   <td>{{ s.email }}</td></tr>{% endfor %}
 </table>
 {% else %}<p class="muted">No students assigned.</p>{% endif %}
</div>
{% endfor %}
<p class="muted">To assign, change or remove an advisor, open a student and use the Advisor section.</p>
{% endblock %}"""

app.jinja_loader = DictLoader({
    "base.html": BASE, "students.html": STUDENTS, "student.html": STUDENT,
    "offerings.html": OFFERINGS, "roster.html": ROSTER, "advisors.html": ADVISORS,
})

init_db()

if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
