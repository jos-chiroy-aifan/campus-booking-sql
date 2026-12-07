-- ============================================================================
-- 1. USUARIOS Y ESPECIALIZACIONES
-- ============================================================================

INSERT INTO app_user (institutional_code, full_name, email, phone, user_type) VALUES
('STU-2026-01', 'Ana Gómez López',     'ana.gomez@universidad.edu',     '555-0101', 'STUDENT'),
('STU-2026-02', 'Carlos Ruiz Martín',  'carlos.ruiz@universidad.edu',   '555-0102', 'STUDENT'),
('PRF-2026-01', 'Dra. Elena Torres',   'elena.torres@universidad.edu',  '555-0201', 'PROFESSOR'),
('TCH-2026-01', 'Marcos Vega Solís',   'marcos.vega@universidad.edu',   '555-0301', 'TECHNICIAN');

INSERT INTO student (user_id, career, semester) VALUES
(1, 'Ingeniería en Sistemas Computacionales', 6),
(2, 'Ingeniería Industrial', 4);

INSERT INTO professor (user_id, department, academic_rank) VALUES
(3, 'Ciencias de la Computación', 'Profesora Titular');

INSERT INTO technician (user_id, specialty_area, shift) VALUES
(4, 'Soporte Audiovisual y Laboratorios', 'Matutino');

-- ============================================================================
-- 2. RECURSOS Y ESPECIALIZACIONES
-- ============================================================================

INSERT INTO resource (resource_code, name, location, operational_status, resource_type) VALUES
('CLS-A101', 'Aula Magna 101',               'Edificio A, Planta 1', 'AVAILABLE',   'CLASSROOM'),
('LAB-B204', 'Laboratorio de Redes y Cloud', 'Edificio B, Planta 2', 'AVAILABLE',   'LABORATORY'),
('EQP-P015', 'Proyector Láser Epson 4K',     'Almacén Central',      'AVAILABLE',   'EQUIPMENT'),
('EQP-O099', 'Osciloscopio Digital Tek',     'Laboratorio Física',   'MAINTENANCE', 'EQUIPMENT');

INSERT INTO classroom (resource_id, building, floor, seat_capacity) VALUES
(1, 'Edificio A', 1, 60);

INSERT INTO laboratory (resource_id, lab_type, workstation_count, safety_level) VALUES
(2, 'Redes y Ciberseguridad', 25, 'Nivel Medio');

INSERT INTO equipment (resource_id, brand, model, serial_number, is_portable) VALUES
(3, 'Epson',     'EB-L200F', 'SN-EPS-9981', TRUE),
(4, 'Tektronix', 'TBS1052C', 'SN-TEK-4410', FALSE);

-- ============================================================================
-- 3. RESERVA PENDIENTE VENCIDA PARA PRUEBA DE CURSOR
-- ============================================================================

INSERT INTO reservation (user_id, created_at, status, purpose) VALUES
(2, '2026-11-10 10:00:00', 'PENDING', 'Presentación de proyecto de cátedra');

INSERT INTO reservation_line (reservation_id, line_number, resource_id, reservation_date, start_time, end_time) VALUES
(1, 1, 3, '2026-11-15', '08:00:00', '10:30:00');