CREATE TABLE IF NOT EXISTS rtcm_messages (
    rtcm_id BIGSERIAL,
    mountpoint_id INT NOT NULL,
    time_received TIMESTAMPTZ NOT NULL,
    msg_type SMALLINT NOT NULL,
    msg_size INTEGER,
    obs_epoch TIMESTAMPTZ,
    sat_count INTEGER
);

CREATE UNIQUE INDEX idx_rtcm_time_id ON rtcm_messages(time_received, rtcm_id);

SELECT create_hypertable('rtcm_messages', by_range('time_received', INTERVAL '1 day'));

CREATE INDEX ON rtcm_messages(mountpoint_id, time_received DESC, rtcm_id, msg_type);
