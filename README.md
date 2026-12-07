# campus-booking-sql

Containerized **PostgreSQL 16** database for university resource reservations. Designed with **Extended E-R (EER) modeling** (supertype/subtype specialization), **Third Normal Form (3NF)** relational DDL/DML scripts, and server-side **PL/pgSQL automations** including functions, stored procedures, explicit cursors, and audit triggers.

## Features

- **Extended E-R Modeling (3NF):** Disjoint supertype/subtype hierarchies for users (`student`, `professor`, `technician`) and campus resources (`classroom`, `laboratory`, `equipment`), plus a weak entity (`reservation_line`) with composite primary key.
- **Role-Based Booking Workflow:** Automated reservation creation via stored procedure (`sp_create_reservation`) that confirms bookings immediately for `PROFESSOR` and `TECHNICIAN` users while marking `STUDENT` bookings as `PENDING`.
- **Overlap & Availability Protection:** Row-level `BEFORE INSERT OR UPDATE` trigger (`trg_prevent_overlap`) that blocks reservations on unavailable resources (`MAINTENANCE` / `RETIRED`) and prevents scheduling conflicts.
- **Automatic Status Auditing:** Row-level `AFTER INSERT OR UPDATE` trigger (`trg_audit_reservation_status`) that records every reservation lifecycle transition in `audit_log`.
- **Batch Expiration via Explicit Cursor:** Stored procedure (`sp_expire_overdue_reservations`) using an explicit PL/pgSQL cursor to transition overdue `PENDING` reservations to `EXPIRED`.
- **Reserved Hours Calculation:** Reusable SQL function (`fn_calculate_reserved_hours`) computing active reserved hours per reservation or per user.
- **Zero-Config Docker Setup:** Auto-initializes schema, automations, and seed data on container startup via `/docker-entrypoint-initdb.d`.

## Project Structure

```text
campus-booking-sql/
├── docker-compose.yml              # PostgreSQL 16 Alpine service & volume config
├── init/
│   ├── 01_schema.sql               # 3NF DDL tables, constraints, and EER subtypes
│   ├── 02_automations.sql          # Functions, triggers, stored procedures, and cursor
│   └── 03_seed_data.sql            # Sample users, resources, and test reservation
├── tests/
│   └── 04_verification_tests.sql   # End-to-end SQL verification scenarios
├── LICENSE                         # MIT License
└── README.md
```

## Database Architecture

### Entity-Relationship Overview

```mermaid
erDiagram
    app_user ||--o| student : specializes
    app_user ||--o| professor : specializes
    app_user ||--o| technician : specializes
    app_user ||--o{ reservation : creates

    resource ||--o| classroom : specializes
    resource ||--o| laboratory : specializes
    resource ||--o| equipment : specializes
    resource ||--o{ reservation_line : booked_in

    reservation ||--|{ reservation_line : contains
    reservation ||--o{ audit_log : tracked_by
```

### Schema Summary

| Group | Tables | Key Design Details |
| :--- | :--- | :--- |
| **Users (EER)** | `app_user`, `student`, `professor`, `technician` | Shared primary key (`user_id`) with `ON DELETE CASCADE`; `user_type` enforced via `CHECK`. |
| **Resources (EER)** | `resource`, `classroom`, `laboratory`, `equipment` | Shared primary key (`resource_id`) with `ON DELETE CASCADE`; tracks `operational_status` (`AVAILABLE`, `MAINTENANCE`, `RETIRED`). |
| **Bookings & Audit** | `reservation`, `reservation_line`, `audit_log` | `reservation_line` uses composite PK `(reservation_id, line_number)` and validates `end_time > start_time`. |

### PL/pgSQL Automations

| Object | Type | Description |
| :--- | :--- | :--- |
| `fn_calculate_reserved_hours(p_user_id, p_reservation_id)` | Function | Returns total active (`PENDING` / `CONFIRMED`) reserved hours rounded to 2 decimals. |
| `trg_prevent_overlap` (`fn_check_reservation_overlap`) | Trigger | Prevents booking resources not in `AVAILABLE` status and rejects overlapping time windows. |
| `trg_audit_reservation_status` (`fn_log_reservation_status_change`) | Trigger | Logs initial status and subsequent status changes into `audit_log` with timestamp and `CURRENT_USER`. |
| `sp_create_reservation(...)` | Procedure | Validates user and time range, assigns initial status by role, and inserts reservation + line item. |
| `sp_expire_overdue_reservations()` | Procedure (Cursor) | Iterates through overdue `PENDING` reservations using an explicit cursor and updates them to `EXPIRED`. |

## Getting Started

### Prerequisites

- [Docker](https://www.docker.com/) and Docker Compose v2

### 1. Start the Database

```bash
docker compose up -d
```

On first startup, PostgreSQL automatically executes the scripts in `init/` in alphabetical order:
1. `01_schema.sql`
2. `02_automations.sql`
3. `03_seed_data.sql`

### 2. Connection Parameters

| Parameter | Default Value |
| :--- | :--- |
| **Host** | `localhost` |
| **Port** | `5432` |
| **Database** | `campus_booking` |
| **User** | `booking_admin` |
| **Password** | `booking_secret_password` |

Connect interactively using `psql`:

```bash
docker exec -it campus_booking_db psql -U booking_admin -d campus_booking
```

## Running Verification Tests

The script `tests/04_verification_tests.sql` validates four end-to-end scenarios:

1. **Valid Bookings & Hours Calculation:** Creates bookings for a professor (`CONFIRMED`) and a student (`PENDING`), then verifies `fn_calculate_reserved_hours`.
2. **Overlap Rejection:** Attempts a conflicting booking on Laboratory ID `2` and verifies `trg_prevent_overlap` raises an exception.
3. **Status Audit Trail:** Manually approves a `PENDING` reservation and inspects `audit_log`.
4. **Overdue Expiration Cursor:** Runs `sp_expire_overdue_reservations()` and confirms the seeded overdue reservation is updated to `EXPIRED` and audited.

Run the verification script against the running container:

```bash
docker exec -i campus_booking_db psql -U booking_admin -d campus_booking < tests/04_verification_tests.sql
```

> **Note:** Test 2 intentionally triggers a scheduling conflict exception to prove `trg_prevent_overlap` works. Without `-v ON_ERROR_STOP=1`, `psql` reports the expected error and continues running Tests 3 and 4.

## Resetting the Database

To wipe the persisted Docker volume and re-run all initialization scripts from scratch:

```bash
docker compose down -v
docker compose up -d
```

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
