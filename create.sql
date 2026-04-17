CREATE TABLE circuits (
    circuitid INTEGER PRIMARY KEY,
    circuitref VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(50),
    location VARCHAR(60),
    country VARCHAR(60)
);

CREATE TABLE constructors (
    constructorid INTEGER PRIMARY KEY,
    constructorref VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(50),
    nationality VARCHAR(50)
);

CREATE TABLE drivers (
    driverid INTEGER PRIMARY KEY,
    driverref VARCHAR(50) UNIQUE NOT NULL,
    number INTEGER DEFAULT NULL,
    code VARCHAR(10) DEFAULT NULL,
    forename VARCHAR(50),
    surname VARCHAR(50),
    dob DATE,
    nationality VARCHAR(50)
);

CREATE TABLE status (
    statusid INTEGER PRIMARY KEY,
    status VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE races (
    raceid INTEGER PRIMARY KEY,
    year INTEGER NOT NULL,
    round INTEGER NOT NULL,
    circuitid INTEGER REFERENCES circuits(circuitid),
    date DATE,
    time TIME DEFAULT NULL,
    UNIQUE(year, round)
);

CREATE TABLE constructor_results (
    constructorresultid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    constructorid INTEGER REFERENCES constructors(constructorid),
    points DOUBLE PRECISION,
    status VARCHAR(10) DEFAULT NULL,
    UNIQUE(raceid, constructorid)
);

CREATE TABLE constructor_standings (
    constructorstandingsid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    constructorid INTEGER REFERENCES constructors(constructorid),
    points DOUBLE PRECISION,
    position INTEGER,
    wins INTEGER,
    UNIQUE(raceid, constructorid)
);

CREATE TABLE driver_standings (
    driverstandingsid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    points DOUBLE PRECISION,
    position INTEGER,
    wins INTEGER,
    UNIQUE(raceid, driverid)
);

CREATE TABLE lap_times (
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    lap INTEGER,
    position INTEGER,
    time TIME,
    milliseconds INTEGER,
    PRIMARY KEY (raceid, driverid, lap)
);

CREATE TABLE pit_stops (
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    stop INTEGER,
    lap INTEGER,
    time TIME,
    duration TIME,
    milliseconds INTEGER,
    PRIMARY KEY (raceid, driverid, stop)
);

CREATE TABLE qualifying (
    qualifyid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    constructorid INTEGER REFERENCES constructors(constructorid),
    number INTEGER,
    position INTEGER,
    q1 TIME DEFAULT NULL,
    q2 TIME DEFAULT NULL,
    q3 TIME DEFAULT NULL,
    UNIQUE(raceid, driverid)
);

CREATE TABLE results (
    resultid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    constructorid INTEGER REFERENCES constructors(constructorid),
    number INTEGER,
    grid INTEGER,
    position INTEGER DEFAULT NULL,
    points DOUBLE PRECISION,
    laps INTEGER,
    fastestlap INTEGER DEFAULT NULL,
    statusid INTEGER REFERENCES status(statusid)
);

CREATE TABLE sprint_results (
    resultid INTEGER PRIMARY KEY,
    raceid INTEGER REFERENCES races(raceid),
    driverid INTEGER REFERENCES drivers(driverid),
    constructorid INTEGER REFERENCES constructors(constructorid),
    number INTEGER,
    grid INTEGER,
    position INTEGER DEFAULT NULL,
    points DOUBLE PRECISION,
    laps INTEGER,
    fastestlap INTEGER DEFAULT NULL,
    statusid INTEGER REFERENCES status(statusid),
    UNIQUE(raceid, driverid)
);