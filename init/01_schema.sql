-- ============================================================================
-- 1. SUPERENTIDAD Y SUBTIPOS DE USUARIOS
-- ============================================================================

CREATE TABLE app_user (
    user_id            SERIAL PRIMARY KEY,
    institutional_code VARCHAR(20)  NOT NULL UNIQUE,
    full_name          VARCHAR(120) NOT NULL,
    email              VARCHAR(120) NOT NULL UNIQUE,
    phone              VARCHAR(20),
    user_type          VARCHAR(20)  NOT NULL,
    CONSTRAINT chk_user_type CHECK (user_type IN ('STUDENT', 'PROFESSOR', 'TECHNICIAN'))
);

CREATE TABLE student (
    user_id  INT PRIMARY KEY,
    career   VARCHAR(100) NOT NULL,
    semester INT          NOT NULL CHECK (semester BETWEEN 1 AND 12),
    CONSTRAINT fk_student_user FOREIGN KEY (user_id)
        REFERENCES app_user(user_id) ON DELETE CASCADE
);

CREATE TABLE professor (
    user_id       INT PRIMARY KEY,
    department    VARCHAR(100) NOT NULL,
    academic_rank VARCHAR(60)  NOT NULL,
    CONSTRAINT fk_professor_user FOREIGN KEY (user_id)
        REFERENCES app_user(user_id) ON DELETE CASCADE
);

CREATE TABLE technician (
    user_id        INT PRIMARY KEY,
    specialty_area VARCHAR(100) NOT NULL,
    shift          VARCHAR(30)  NOT NULL,
    CONSTRAINT fk_technician_user FOREIGN KEY (user_id)
        REFERENCES app_user(user_id) ON DELETE CASCADE
);

-- ============================================================================
-- 2. SUPERENTIDAD Y SUBTIPOS DE RECURSOS
-- ============================================================================

CREATE TABLE resource (
    resource_id        SERIAL PRIMARY KEY,
    resource_code      VARCHAR(20)  NOT NULL UNIQUE,
    name               VARCHAR(100) NOT NULL,
    location           VARCHAR(100) NOT NULL,
    operational_status VARCHAR(20)  NOT NULL DEFAULT 'AVAILABLE',
    resource_type      VARCHAR(20)  NOT NULL,
    CONSTRAINT chk_operational_status CHECK (operational_status IN ('AVAILABLE', 'MAINTENANCE', 'RETIRED')),
    CONSTRAINT chk_resource_type      CHECK (resource_type IN ('CLASSROOM', 'LABORATORY', 'EQUIPMENT'))
);

CREATE TABLE classroom (
    resource_id   INT PRIMARY KEY,
    building      VARCHAR(60) NOT NULL,
    floor         INT         NOT NULL,
    seat_capacity INT         NOT NULL CHECK (seat_capacity > 0),
    CONSTRAINT fk_classroom_resource FOREIGN KEY (resource_id)
        REFERENCES resource(resource_id) ON DELETE CASCADE
);

CREATE TABLE laboratory (
    resource_id       INT PRIMARY KEY,
    lab_type          VARCHAR(80) NOT NULL,
    workstation_count INT         NOT NULL CHECK (workstation_count > 0),
    safety_level      VARCHAR(30) NOT NULL,
    CONSTRAINT fk_laboratory_resource FOREIGN KEY (resource_id)
        REFERENCES resource(resource_id) ON DELETE CASCADE
);

CREATE TABLE equipment (
    resource_id   INT PRIMARY KEY,
    brand         VARCHAR(60) NOT NULL,
    model         VARCHAR(60) NOT NULL,
    serial_number VARCHAR(80) NOT NULL UNIQUE,
    is_portable   BOOLEAN     NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_equipment_resource FOREIGN KEY (resource_id)
        REFERENCES resource(resource_id) ON DELETE CASCADE
);

-- ============================================================================
-- 3. RESERVAS, ENTIDAD DÉBIL Y AUDITORÍA
-- ============================================================================

CREATE TABLE reservation (
    reservation_id SERIAL PRIMARY KEY,
    user_id        INT          NOT NULL,
    created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status         VARCHAR(20)  NOT NULL DEFAULT 'PENDING',
    purpose        VARCHAR(200),
    CONSTRAINT fk_reservation_user    FOREIGN KEY (user_id) REFERENCES app_user(user_id),
    CONSTRAINT chk_reservation_status CHECK (status IN ('PENDING', 'CONFIRMED', 'CANCELLED', 'EXPIRED'))
);

CREATE TABLE reservation_line (
    reservation_id   INT  NOT NULL,
    line_number      INT  NOT NULL,
    resource_id      INT  NOT NULL,
    reservation_date DATE NOT NULL,
    start_time       TIME NOT NULL,
    end_time         TIME NOT NULL,
    PRIMARY KEY (reservation_id, line_number),
    CONSTRAINT fk_line_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation(reservation_id) ON DELETE CASCADE,
    CONSTRAINT fk_line_resource    FOREIGN KEY (resource_id)
        REFERENCES resource(resource_id),
    CONSTRAINT chk_line_time_range CHECK (end_time > start_time)
);

CREATE TABLE audit_log (
    audit_id        SERIAL PRIMARY KEY,
    reservation_id  INT         NOT NULL,
    previous_status VARCHAR(20),
    new_status      VARCHAR(20) NOT NULL,
    changed_at      TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by      VARCHAR(60) NOT NULL,
    CONSTRAINT fk_audit_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservation(reservation_id) ON DELETE CASCADE
);