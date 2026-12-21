# TechFlow — Centralized Internship Recruitment Management System 🎯

> An Oracle relational database, with a full-stack application built on top, that replaces fragmented spreadsheets with a centralized "Single Source of Truth" for high-volume tech recruitment.

[![Course](https://img.shields.io/badge/Course-DAMG_6210-blue)](https://catalog.northeastern.edu/)
[![Database](https://img.shields.io/badge/Database-Oracle-red)](https://www.oracle.com/database/)
[![SQL](https://img.shields.io/badge/SQL-Oracle_SQL_%2B_PL%2FSQL-orange)](#-sql-implementation)
[![Team](https://img.shields.io/badge/Team-3_Members-purple)](#-team)
[![Grade](https://img.shields.io/badge/Grade-A-success)](#)

> 📌 **About this repository:** This repository contains the complete Oracle SQL implementation of TechFlow: DDL, seed data, views, indexes, triggers, stored procedures, and analytical queries. The Node.js backend and React frontend are not included.

---

## 🎯 Project Overview

TechFlow is a relational database system built to solve the operational bottlenecks of **high-volume internship recruitment** in the technology sector. A centralized Oracle schema replaces fragmented, error-prone spreadsheets with one pipeline for candidate tracking, interview scheduling, and standardized technical evaluation.

**Projected business impact:** ~40% reduction in administrative overhead, faster hiring cycles, and better hiring decisions through structured data.

---

## 👤 My Role

**SQL Implementation & Technical Documentation Lead** (Team of 3)

Responsible for turning the team's database design into working Oracle SQL, and for Sections 1, 7, and 8 of the project deliverable:

- 🛠️ **Led the SQL implementation** of the 15-table schema — dependency-ordered DDL with named primary key, foreign key, unique, and check constraints, and identity-based primary keys
- 🗃️ **Implemented database objects** — 5 views, 12 indexes, 3 triggers, 2 stored functions, 2 stored procedures, 1 sequence, and 5 synonyms
- 📊 **Wrote analytical SQL** — recruitment funnel, rejection-reason distribution, candidate scoring, subqueries, MERGE upsert, and transaction control
- 🌱 **Prepared the seed dataset** — 18 candidates, 28 applications, and 14 interviews with feedback
- 📝 **Documented the implementation** — project overview, SQL script library, query reports, database objects, application architecture, and conclusions

---

## 🏗️ System Architecture

| Layer | Technology | Role |
|-------|-----------|------|
| **Database** | Oracle (identity columns, PL/SQL) | 15 tables, 12 indexes, 5 views, 3 triggers |
| **Backend** | Node.js + Express | 20+ REST endpoints, connection pooling |
| **Frontend** | React + TypeScript + Vite + Tailwind CSS | 5 page components |
| **Security** | RBAC + bind variables | SQL injection prevention at the driver level |

---

## 🗄️ Database Design

![TechFlow ERD](images/ERD.png)

*TechFlow Entity-Relationship Diagram — 15 entities, 16 relationships, Crow's-Foot notation (ERD design: Renna Wu)*

### 6 Functional Modules

| # | Module | Entities | Purpose |
|---|--------|----------|---------|
| 1 | **Organizational** | Departments, Locations, Roles | Foundation tables with no FK dependencies |
| 2 | **User Management** | Users (consolidated) | Single table with role-based differentiation |
| 3 | **Core Recruitment** | Candidates, Vendor_Integrations, Jobs, Application_Stages, Rejection_Reasons, Applications | Primary data flow from sourcing to outcome |
| 4 | **Skills & Matching** | Skills, Candidate_Skills (M:N bridge) | Proficiency-scored skill matching (1–5) |
| 5 | **Evaluation & Feedback** | Interviews, Interview_Feedback | Panel interview support with separate scoring |
| 6 | **Governance & Audit** | Audit_Logs | Record-level activity tracking |

---

## 💡 Key Design Decisions

- **User table consolidation** — separate Recruiters, Hiring_Managers, and Users tables were merged into one `Users` table with `role_id → Roles`, which simplifies joins across the whole schema.
- **Centralized rejection tracking** — a `Rejection_Reasons` table with a nullable FK from `Applications` documents why candidates are rejected, enabling funnel analysis and bias auditing.
- **Panel interview support** — `user_id` sits on both `Interviews` (assigned interviewer) and `Interview_Feedback` (feedback author), so several evaluators can score one session.
- **Vendor soft deletion** — an `is_active` flag on `Vendor_Integrations` retires a job board without orphaning historical job postings.
- **Application-level cascade delete** — no `ON DELETE CASCADE` in the DDL; the API deletes children before parents inside one transaction, after confirming the number of affected records.

---

## ⚡ SQL Implementation

| SQL Feature | Use Case | File |
|-------------|----------|------|
| **Views, indexes, synonyms** | Pre-built reports and faster joins | `sql/03_other_objects.sql` |
| **Triggers** | Automatic audit logging and feedback validation | `sql/03_other_objects.sql` |
| **Stored functions & procedures** | Candidate scoring, stage counts, advancing and rejecting applications | `sql/03_other_objects.sql` |
| **Analytic aggregate** (`SUM() OVER ()`) | Rejection-reason distribution with percentages | `sql/02_seed_data_and_queries.sql` |
| **Scalar, correlated & IN subqueries** | Above-average candidates, repeat applicants, jobs with rejections | `sql/04_advanced_queries.sql` |
| **MERGE** | Upsert candidate skills without duplicate violations | `sql/04_advanced_queries.sql` |
| **TCL** (SAVEPOINT, ROLLBACK TO, COMMIT) | Undo an accidental rejection while keeping a valid stage update | `sql/04_advanced_queries.sql` |
| **Single-row & group functions** | Data cleanup and dashboard summary metrics | `sql/04_advanced_queries.sql` |

---

## 🗃️ Database Objects Summary

| Object Type | Count | Purpose |
|-------------|:-----:|---------|
| Tables | 15 | 3NF-normalized entities across 6 modules |
| Indexes | 12 | FK columns and frequent WHERE / ORDER BY targets |
| Views | 5 | Funnel, candidate scores, rejections, skills, jobs |
| Synonyms | 5 | Reporting shortcuts (`SELECT * FROM funnel`) |
| Triggers | 3 | Audit logging and feedback validation |
| Stored functions & procedures | 4 | `fn_candidate_score`, `fn_stage_count`, `sp_advance_stage`, `sp_reject_application` |
| Sequences | 1 explicit + identity-based | Audit log numbering and auto-generated primary keys |

---

## 🖼️ Application Screenshots

The team built a React frontend and a Node.js/Express API on top of this schema; every page reads and writes the live Oracle database.

### Candidates

![Candidates Page](images/01_candidates.png)

Candidate management with search across name, email, and phone, plus inline edit and delete.

### Job Postings

![Jobs Page](images/02_jobs.png)

Job postings with normalized department and location references. Deleting a job cascades through its applications and feedback in a single transaction.

### Recruitment Pipeline

![Applications Page](images/03_applications.png)

Pipeline stage and final outcome are tracked separately, so an application can sit at "Offer" while its outcome is still "Pending".

### Interview Feedback

![Feedback Page](images/04_feedback.png)

Technical and communication scores (0–10) with qualitative notes.

---

## 📁 Files & How to Run

| File | Contents |
|------|----------|
| `sql/01_create_tables.sql` | DDL for all 15 tables and their constraints |
| `sql/02_seed_data_and_queries.sql` | Seed data and demo reporting queries |
| `sql/03_other_objects.sql` | Views, indexes, sequence, synonyms, triggers, functions, procedures |
| `sql/04_advanced_queries.sql` | Subqueries, MERGE, transaction control, single-row and group functions |

Written for Oracle 21c/23c. Connect as the schema owner (for example in SQL Developer or SQLcl) and run the scripts in order, `01` to `04`.

---

## 📊 Project Metrics

| Metric | Value |
|--------|------:|
| Entities (normalized to 3NF) | 15 |
| Functional modules | 6 |
| Relationships | 16 |
| Database indexes | 12 |
| REST API endpoints | 20+ |
| Sample candidates (seed data) | 18 |
| Sample applications (seed data) | 28 |
| Team size | 3 |

---

## 👥 Team

3-person team project for DAMG 6210 (Spring 2026):

- **Renna Wu** — project lead, database architecture, ERD design, RBAC model, and React frontend
- **Azeezat Abolaji** — business analysis, schema revisions, Oracle integration, and full-stack integration
- **Yuedong Xu** — SQL implementation and technical documentation

Original team repository: [RennaWu/techflow-rdbms](https://github.com/RennaWu/techflow-rdbms). The ERD image and application screenshots come from that repository, which is released under the MIT License.

---

## 📋 Context

**Course:** DAMG 6210 — Data Management and Database Design
**Institution:** Northeastern University, College of Engineering
**Term:** Spring 2026
**Version:** 3.0

💼 **LinkedIn:** [linkedin.com/in/yuedong-xu-821aa4365](https://www.linkedin.com/in/yuedong-xu-821aa4365/)
