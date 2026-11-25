CREATE TABLE IF NOT EXISTS observations(
    obs_id BIGSERIAL,
    rtcm_id BIGINT NOT NULL, -- REFERENCES rtcm_messages(rtcm_id) ON DELETE CASCADE,
    obs_epoch TIMESTAMPTZ NOT NULL,
    sat_sys CHAR(1),
    sat_id INT,
    sat_signal CHAR(2),
    obs_code DOUBLE PRECISION,
    obs_phase DOUBLE PRECISION,
    obs_doppler DOUBLE PRECISION,
    obs_snr DOUBLE PRECISION,
    obs_lock_time_indicator INTEGER
);

CREATE UNIQUE INDEX idx_obs_time_id ON observations(obs_epoch, obs_id);

SELECT create_hypertable('observations', by_range('obs_epoch', INTERVAL '1 day'));

CREATE INDEX ON observations(rtcm_id, sat_id);
