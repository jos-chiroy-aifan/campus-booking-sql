-- ============================================================================
-- 1. FUNCIÓN SQL: Cálculo de horas reservadas por reserva o por usuario
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_calculate_reserved_hours(
    p_user_id        INT DEFAULT NULL,
    p_reservation_id INT DEFAULT NULL
)
RETURNS NUMERIC(10, 2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_hours NUMERIC(10, 2) := 0.00;
BEGIN
    IF p_user_id IS NULL AND p_reservation_id IS NULL THEN
        RAISE EXCEPTION 'Debe proporcionar un user_id o un reservation_id para calcular las horas.';
    END IF;

    SELECT COALESCE(
        ROUND(SUM(EXTRACT(EPOCH FROM (rl.end_time - rl.start_time)) / 3600.0)::NUMERIC, 2),
        0.00
    )
    INTO v_total_hours
    FROM reservation r
    INNER JOIN reservation_line rl ON r.reservation_id = rl.reservation_id
    WHERE r.status IN ('PENDING', 'CONFIRMED')
      AND (p_reservation_id IS NULL OR r.reservation_id = p_reservation_id)
      AND (p_user_id IS NULL OR r.user_id = p_user_id);

    RETURN v_total_hours;
END;
$$;

-- ============================================================================
-- 2. DISPARADOR 1: Prevención de solapamientos y validación de disponibilidad
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_check_reservation_overlap()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_resource_status VARCHAR(20);
    v_conflict_count  INT;
BEGIN
    SELECT operational_status
    INTO v_resource_status
    FROM resource
    WHERE resource_id = NEW.resource_id;

    IF v_resource_status IS NULL THEN
        RAISE EXCEPTION 'El recurso con ID % no existe.', NEW.resource_id;
    END IF;

    IF v_resource_status <> 'AVAILABLE' THEN
        RAISE EXCEPTION 'El recurso % no está disponible actualmente. Estado actual: %.',
            NEW.resource_id, v_resource_status;
    END IF;

    SELECT COUNT(*)
    INTO v_conflict_count
    FROM reservation_line rl
    INNER JOIN reservation r ON rl.reservation_id = r.reservation_id
    WHERE rl.resource_id = NEW.resource_id
      AND rl.reservation_date = NEW.reservation_date
      AND r.status IN ('PENDING', 'CONFIRMED')
      AND NOT (rl.reservation_id = NEW.reservation_id AND rl.line_number = NEW.line_number)
      AND (NEW.start_time < rl.end_time AND NEW.end_time > rl.start_time);

    IF v_conflict_count > 0 THEN
        RAISE EXCEPTION 'Conflicto de horario: el recurso % ya tiene una reserva activa en la fecha % entre % y %.',
            NEW.resource_id, NEW.reservation_date, NEW.start_time, NEW.end_time;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_prevent_overlap
BEFORE INSERT OR UPDATE ON reservation_line
FOR EACH ROW
EXECUTE FUNCTION fn_check_reservation_overlap();

-- ============================================================================
-- 3. DISPARADOR 2: Auditoría automática de cambios de estado
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_log_reservation_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_log (reservation_id, previous_status, new_status, changed_at, changed_by)
        VALUES (NEW.reservation_id, NULL, NEW.status, CURRENT_TIMESTAMP, CURRENT_USER);
    ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO audit_log (reservation_id, previous_status, new_status, changed_at, changed_by)
        VALUES (NEW.reservation_id, OLD.status, NEW.status, CURRENT_TIMESTAMP, CURRENT_USER);
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_reservation_status
AFTER INSERT OR UPDATE OF status ON reservation
FOR EACH ROW
EXECUTE FUNCTION fn_log_reservation_status_change();

-- ============================================================================
-- 4. PROCEDIMIENTO ALMACENADO: Creación validada de reservas
-- ============================================================================

CREATE OR REPLACE PROCEDURE sp_create_reservation(
    p_user_id          INT,
    p_resource_id      INT,
    p_reservation_date DATE,
    p_start_time       TIME,
    p_end_time         TIME,
    p_purpose          VARCHAR(200),
    INOUT p_reservation_id INT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_user_type      VARCHAR(20);
    v_initial_status VARCHAR(20);
BEGIN
    SELECT user_type
    INTO v_user_type
    FROM app_user
    WHERE user_id = p_user_id;

    IF v_user_type IS NULL THEN
        RAISE EXCEPTION 'El usuario con ID % no está registrado en el sistema.', p_user_id;
    END IF;

    IF p_end_time <= p_start_time THEN
        RAISE EXCEPTION 'La hora de finalización debe ser posterior a la hora de inicio.';
    END IF;

    IF v_user_type IN ('PROFESSOR', 'TECHNICIAN') THEN
        v_initial_status := 'CONFIRMED';
    ELSE
        v_initial_status := 'PENDING';
    END IF;

    INSERT INTO reservation (user_id, status, purpose)
    VALUES (p_user_id, v_initial_status, p_purpose)
    RETURNING reservation_id INTO p_reservation_id;

    INSERT INTO reservation_line (
        reservation_id, line_number, resource_id, reservation_date, start_time, end_time
    )
    VALUES (
        p_reservation_id, 1, p_resource_id, p_reservation_date, p_start_time, p_end_time
    );

    RAISE NOTICE 'Reserva % creada correctamente con estado %.', p_reservation_id, v_initial_status;
END;
$$;

-- ============================================================================
-- 5. CURSOR: Procesamiento de reservas pendientes vencidas
-- ============================================================================

CREATE OR REPLACE PROCEDURE sp_expire_overdue_reservations()
LANGUAGE plpgsql
AS $$
DECLARE
    cur_overdue CURSOR FOR
        SELECT DISTINCT r.reservation_id
        FROM reservation r
        INNER JOIN reservation_line rl ON r.reservation_id = rl.reservation_id
        WHERE r.status = 'PENDING'
          AND (rl.reservation_date + rl.start_time) < CURRENT_TIMESTAMP;

    v_res_id        INT;
    v_expired_count INT := 0;
BEGIN
    OPEN cur_overdue;

    LOOP
        FETCH cur_overdue INTO v_res_id;
        EXIT WHEN NOT FOUND;

        UPDATE reservation
        SET status = 'EXPIRED'
        WHERE reservation_id = v_res_id;

        v_expired_count := v_expired_count + 1;
        RAISE NOTICE 'Reserva % marcada como EXPIRED por vencimiento.', v_res_id;
    END LOOP;

    CLOSE cur_overdue;

    RAISE NOTICE 'Proceso finalizado. Total de reservas expiradas: %.', v_expired_count;
END;
$$;