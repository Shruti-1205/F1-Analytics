-- =====================================================================
-- F1 DATABASE - DuckDB schema (ported from Postgres create.sql)
-- =====================================================================
-- DuckDB supports Postgres-style DDL. Key differences vs create.sql:
--   - DOUBLE PRECISION → DOUBLE (both work, DOUBLE is canonical)
--   - FK constraints are enforced; load order in load_duckdb.sql matters
--   - Use CREATE OR REPLACE so re-running is idempotent
-- =====================================================================

CREATE OR REPLACE TABLE circuits (
    circuitid   INTEGER PRIMARY KEY,
    circuitref  VARCHAR UNIQUE NOT NULL,
    name        VARCHAR,
    location    VARCHAR,
    country     VARCHAR
);

CREATE OR REPLACE TABLE constructors (
    constructorid   INTEGER PRIMARY KEY,
    constructorref  VARCHAR UNIQUE NOT NULL,
    name            VARCHAR,
    nationality     VARCHAR
);

CREATE OR REPLACE TABLE drivers (
    driverid     INTEGER PRIMARY KEY,
    driverref    VARCHAR UNIQUE NOT NULL,
    number       INTEGER,
    code         VARCHAR,
    forename     VARCHAR,
    surname      VARCHAR,
    dob          DATE,
    nationality  VARCHAR
);

CREATE OR REPLACE TABLE status (
    statusid  INTEGER PRIMARY KEY,
    status    VARCHAR UNIQUE NOT NULL
);

CREATE OR REPLACE TABLE races (
    raceid     INTEGER PRIMARY KEY,
    year       INTEGER NOT NULL,
    round      INTEGER NOT NULL,
    circuitid  INTEGER REFERENCES circuits(circuitid),
    date       DATE,
    time       TIME,
    UNIQUE(year, round)
);

CREATE OR REPLACE TABLE constructor_results (
    constructorresultid  INTEGER PRIMARY KEY,
    raceid               INTEGER REFERENCES races(raceid),
    constructorid        INTEGER REFERENCES constructors(constructorid),
    points               DOUBLE,
    status               VARCHAR,
    UNIQUE(raceid, constructorid)
);

CREATE OR REPLACE TABLE constructor_standings (
    constructorstandingsid  INTEGER PRIMARY KEY,
    raceid                  INTEGER REFERENCES races(raceid),
    constructorid           INTEGER REFERENCES constructors(constructorid),
    points                  DOUBLE,
    position                INTEGER,
    wins                    INTEGER,
    UNIQUE(raceid, constructorid)
);

CREATE OR REPLACE TABLE driver_standings (
    driverstandingsid  INTEGER PRIMARY KEY,
    raceid             INTEGER REFERENCES races(raceid),
    driverid           INTEGER REFERENCES drivers(driverid),
    points             DOUBLE,
    position           INTEGER,
    wins               INTEGER,
    UNIQUE(raceid, driverid)
);

CREATE OR REPLACE TABLE lap_times (
    raceid        INTEGER REFERENCES races(raceid),
    driverid      INTEGER REFERENCES drivers(driverid),
    lap           INTEGER,
    position      INTEGER,
    time          VARCHAR,   -- 'M:SS.mmm' format; milliseconds column is the numeric source of truth
    milliseconds  INTEGER,
    PRIMARY KEY (raceid, driverid, lap)
);

CREATE OR REPLACE TABLE pit_stops (
    raceid        INTEGER REFERENCES races(raceid),
    driverid      INTEGER REFERENCES drivers(driverid),
    stop          INTEGER,
    lap           INTEGER,
    time          TIME,
    duration      TIME,
    milliseconds  INTEGER,
    PRIMARY KEY (raceid, driverid, stop)
);

CREATE OR REPLACE TABLE qualifying (
    qualifyid      INTEGER PRIMARY KEY,
    raceid         INTEGER REFERENCES races(raceid),
    driverid       INTEGER REFERENCES drivers(driverid),
    constructorid  INTEGER REFERENCES constructors(constructorid),
    number         INTEGER,
    position       INTEGER,
    q1             VARCHAR,         -- stored as 'M:SS.mmm' text; converted in views
    q2             VARCHAR,
    q3             VARCHAR,
    UNIQUE(raceid, driverid)
);

CREATE OR REPLACE TABLE results (
    resultid       INTEGER PRIMARY KEY,
    raceid         INTEGER REFERENCES races(raceid),
    driverid       INTEGER REFERENCES drivers(driverid),
    constructorid  INTEGER REFERENCES constructors(constructorid),
    number         INTEGER,
    grid           INTEGER,
    position       INTEGER,
    points         DOUBLE,
    laps           INTEGER,
    fastestlap     INTEGER,
    statusid       INTEGER REFERENCES status(statusid)
);

CREATE OR REPLACE TABLE sprint_results (
    resultid       INTEGER PRIMARY KEY,
    raceid         INTEGER REFERENCES races(raceid),
    driverid       INTEGER REFERENCES drivers(driverid),
    constructorid  INTEGER REFERENCES constructors(constructorid),
    number         INTEGER,
    grid           INTEGER,
    position       INTEGER,
    points         DOUBLE,
    laps           INTEGER,
    fastestlap     INTEGER,
    statusid       INTEGER REFERENCES status(statusid),
    UNIQUE(raceid, driverid)
);
