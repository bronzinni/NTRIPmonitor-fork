CREATE OR REPLACE FUNCTION public.insert_caster(casterData JSON, OUT casterId INT)
RETURNS INT
LANGUAGE plpgsql
AS $$
BEGIN
    -- Insert into casters and get the ID
    INSERT INTO casters(caster, host, username)
    VALUES (
        (casterData->>0)::text, 
        (casterData->>1)::text,
        (casterData->>2)::text
    )
    ON CONFLICT (caster, host, username) DO UPDATE 
    SET caster = EXCLUDED.caster -- Necessary to return caster ID
    RETURNING caster_id INTO casterId;
END;
$$;


CREATE OR REPLACE FUNCTION public.insert_mountpoints(mountpointTable JSON, OUT mountpoint_ids INT[])
RETURNS INT[]
LANGUAGE plpgsql
AS $$
BEGIN
    WITH insertion AS (
        INSERT INTO mountpoints (caster_id, mountpoint, identifier, format, format_details, carrier, nav_system, network, country, latitude, longitude, nmea, solution, generator, compr_encryp, authentication, fee, bitrate, misc)
        SELECT (json_array_elements->>'caster_id')::INT,
            (json_array_elements->>'mountpoint')::VARCHAR(100),
            (json_array_elements->>'identifier')::VARCHAR(100),
            (json_array_elements->>'format')::TEXT,
            (json_array_elements->>'format_details')::TEXT,
            (json_array_elements->>'carrier')::INT,
            (json_array_elements->>'nav_system')::TEXT,
            (json_array_elements->>'network')::TEXT,
            (json_array_elements->>'country')::VARCHAR(3),
            (json_array_elements->>'latitude')::NUMERIC(5,2),
            (json_array_elements->>'longitude')::NUMERIC(5,2),
            (json_array_elements->>'nmea')::INT,
            (json_array_elements->>'solution')::INT,
            (json_array_elements->>'generator')::TEXT,
            (json_array_elements->>'compr_encryp')::TEXT,
            (json_array_elements->>'authentification')::VARCHAR(1),
            (json_array_elements->>'fee')::VARCHAR(1),
            (json_array_elements->>'bitrate')::INT,
            (json_array_elements->>'misc')::TEXT
        FROM json_array_elements(mountpointTable)
        ON CONFLICT (caster_id, mountpoint) DO UPDATE
        SET caster_id = EXCLUDED.caster_id -- Necessary for procedure to return existing mountpoint_id
        RETURNING mountpoint_id
    )
    SELECT array_agg(mountpoint_id) FROM insertion INTO mountpoint_ids;
END;
$$;


CREATE OR REPLACE FUNCTION public.insert_rtcm_messages(decodedframes json, OUT rtcm_ids BIGINT[])
 RETURNS BIGINT[]
 LANGUAGE plpgsql
AS $$
BEGIN
    -- Insert into rtcm_messages and get the IDs
    WITH insertion AS (
        INSERT INTO rtcm_messages (mountpoint_id, time_received, msg_type, msg_size)
        SELECT (json_array_elements->>'mountpoint_id')::integer,
               (json_array_elements->>'time_received')::timestamp without time zone,
               (json_array_elements->>'msg_type')::integer,
               (json_array_elements->>'msg_size')::integer
        FROM json_array_elements(decodedFrames)
        RETURNING rtcm_id
    )
    SELECT array_agg(rtcm_id) FROM insertion INTO rtcm_ids;
END;
$$;


CREATE OR REPLACE FUNCTION public.insert_observations(decodedObsFrame json)
 RETURNS VOID
 LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO observations(rtcm_id, obs_epoch, sat_sys, sat_id, sat_signal, obs_code, obs_phase, obs_doppler, obs_snr, obs_lock_time_indicator)
    SELECT (json_array_elements->>0)::bigint,
           (json_array_elements->>2)::timestamp with time zone,
           (json_array_elements->>4)::char(1),
           (json_array_elements->>5)::integer,
           (json_array_elements->>6)::char(2),
           (json_array_elements->>7)::double precision,
           (json_array_elements->>8)::double precision,
           (json_array_elements->>9)::double precision,
           (json_array_elements->>10)::double precision,
           (json_array_elements->>11)::integer
    FROM json_array_elements(decodedObsFrame);
END;
$$;


CREATE OR REPLACE FUNCTION public.insert_ephemerides_GPS(decodedObsFrame json)
 RETURNS VOID
 LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO ephemerides_GPS(rtcm_id, obs_epoch, sat_id, idot, iode, toc, af2, af1, af0, iodc, crs, deltan, M0, cuc, ecc, cus, sqrta, toe, cic, omega0, cis, i0, crc, omega, omegadot)
    SELECT (json_array_elements->>0)::bigint,
           (json_array_elements->>1)::timestamp with time zone,
           (json_array_elements->>2)::char(3),
           (json_array_elements->>3)::double precision,
           (json_array_elements->>4)::integer, 
           (json_array_elements->>5)::double precision, 
           (json_array_elements->>6)::double precision, 
           (json_array_elements->>7)::double precision, 
           (json_array_elements->>8)::double precision, 
           (json_array_elements->>9)::integer, 

           (json_array_elements->>10)::double precision,
           (json_array_elements->>11)::double precision, 
           (json_array_elements->>12)::double precision,
           (json_array_elements->>13)::double precision, 
           (json_array_elements->>14)::double precision,
           (json_array_elements->>15)::double precision, 
           (json_array_elements->>16)::double precision,

           (json_array_elements->>17)::double precision, 

           (json_array_elements->>18)::double precision,
           (json_array_elements->>19)::double precision, 
           (json_array_elements->>20)::double precision,
           (json_array_elements->>21)::double precision, 
           (json_array_elements->>22)::double precision,
           (json_array_elements->>23)::double precision, 
           (json_array_elements->>24)::double precision
    FROM json_array_elements(decodedObsFrame);
END;
$$;



CREATE OR REPLACE FUNCTION public.insert_disconnect_log(logData JSON, OUT log_id INT)
RETURNS int
LANGUAGE plpgsql
AS $$
BEGIN
    -- Insert into connection_logger and get the ID
    INSERT INTO connection_logger (mountpoint, disconnect_time)
    VALUES (
        (logData->>0)::text, 
        (logData->>1)::timestamp without time zone
    )
    RETURNING id INTO log_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_reconnect_log(logData JSON)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    -- Update reconnect_time in connection_logger
    UPDATE connection_logger
    SET reconnect_time = (logData->>1)::timestamp without time zone
    WHERE id = (logData->>0)::int;
    RETURN;
END;
$$;

CREATE OR REPLACE FUNCTION public.upsert_coordinates(decodedObsFrame JSON)
 RETURNS VOID
 LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO coordinates
    (rtcm_id, mountpoint_id, ecef_x, ecef_y, ecef_z, antHgt)
    SELECT (json_array_elements->>0)::bigint, 
           (json_array_elements->>2)::int, 
           (json_array_elements->>3)::double precision,
           (json_array_elements->>4)::double precision,
           (json_array_elements->>5)::double precision,
           (json_array_elements->>6)::double precision
    FROM json_array_elements(decodedObsFrame)
    ON CONFLICT (mountpoint_id) DO UPDATE SET
        rtcm_id = EXCLUDED.rtcm_id,
        mountpoint_id = EXCLUDED.mountpoint_id,
        ecef_x = EXCLUDED.ecef_x,
        ecef_y = EXCLUDED.ecef_y,
        ecef_z = EXCLUDED.ecef_z,
        antHgt = EXCLUDED.antHgt;
END;
$$;

CREATE OR REPLACE FUNCTION public.cleanup_old_data(retention INTERVAL DEFAULT NULL)
RETURNS SETOF TEXT
LANGUAGE plpgsql
SET lock_timeout = '30s'
AS $$
DECLARE
    deleted_rows BIGINT;
BEGIN
    -- No value given (or NULL from an unset environment variable): use the default
    retention := COALESCE(retention, INTERVAL '2 weeks');

    -- Guard against values like '0' or '1 second' that would drop nearly everything
    IF retention < INTERVAL '1 day' THEN
        RAISE EXCEPTION 'Retention % is too short, refusing to drop data', retention;
    END IF;

    RAISE NOTICE 'Dropping chunks older than %', retention;

    -- Return the names of the dropped chunks, so they show up in the job's log
    RETURN QUERY SELECT drop_chunks('rtcm_messages', older_than => retention)::text;
    RETURN QUERY SELECT drop_chunks('observations',  older_than => retention)::text;

    -- connection_logger is an ordinary table.
    -- Only closed outages are removed; open ones (reconnect_time IS NULL) are kept.
    DELETE FROM connection_logger
    WHERE reconnect_time < now() - retention;
    GET DIAGNOSTICS deleted_rows = ROW_COUNT;
    RETURN NEXT format('connection_logger: %s rows deleted', deleted_rows);
END;
$$;