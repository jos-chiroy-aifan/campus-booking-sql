-- ============================================================================
-- PRUEBA 1: Reserva válida y cálculo de horas reservadas
-- ============================================================================

-- Alta realizada por profesora -> se crea directamente como CONFIRMED (3.00 horas)
CALL sp_create_reservation(
    p_user_id          => 3,
    p_resource_id      => 2,
    p_reservation_date => '2026-12-15',
    p_start_time       => '09:00:00',
    p_end_time         => '12:00:00',
    p_purpose          => 'Práctica guiada de enrutamiento dinámico'
);

-- Alta realizada por estudiante -> se crea como PENDING (2.50 horas)
CALL sp_create_reservation(
    p_user_id          => 1,
    p_resource_id      => 1,
    p_reservation_date => '2026-12-15',
    p_start_time       => '14:00:00',
    p_end_time         => '16:30:00',
    p_purpose          => 'Grupo de estudio de bases de datos'
);

-- Verificación de reservas creadas y cálculo de horas mediante función
SELECT r.reservation_id, u.full_name, u.user_type, r.status,
       fn_calculate_reserved_hours(p_reservation_id => r.reservation_id) AS reservation_hours
FROM reservation r
INNER JOIN app_user u ON r.user_id = u.user_id
ORDER BY r.reservation_id;

SELECT fn_calculate_reserved_hours(p_user_id => 3) AS total_hours_professor;

-- ============================================================================
-- PRUEBA 2: Reserva solapada rechazada por disparador trg_prevent_overlap
-- ============================================================================

-- Intento de reservar el Laboratorio (ID 2) el 2026-12-15 de 10:30 a 13:00
-- Debe fallar porque se cruza con la reserva confirmada de 09:00 a 12:00
CALL sp_create_reservation(
    p_user_id          => 2,
    p_resource_id      => 2,
    p_reservation_date => '2026-12-15',
    p_start_time       => '10:30:00',
    p_end_time         => '13:00:00',
    p_purpose          => 'Taller extracurricular solapado'
);

-- ============================================================================
-- PRUEBA 3: Cambio de estado auditado por disparador trg_audit_reservation_status
-- ============================================================================

-- Aprobación manual de la reserva pendiente del estudiante (ID 3)
UPDATE reservation
SET status = 'CONFIRMED'
WHERE reservation_id = 3;

-- Consulta de trazabilidad en audit_log
SELECT audit_id, reservation_id, previous_status, new_status, changed_at, changed_by
FROM audit_log
ORDER BY audit_id;

-- ============================================================================
-- PRUEBA 4: Expiración automática de reservas pendientes vencidas mediante cursor
-- ============================================================================

-- Ejecución del procedimiento con cursor explícito
CALL sp_expire_overdue_reservations();

-- Verificación final de estados y auditoría generada por el cursor
SELECT reservation_id, user_id, status, purpose
FROM reservation
ORDER BY reservation_id;

SELECT audit_id, reservation_id, previous_status, new_status, changed_at, changed_by
FROM audit_log
WHERE reservation_id = 1
ORDER BY audit_id;