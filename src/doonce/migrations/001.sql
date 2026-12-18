CREATE TABLE meta(id TEXT PRIMARY KEY, clock INTEGER NOT NULL DEFAULT 0);
INSERT INTO meta(id) VALUES(lower(hex(randomblob(12))));
CREATE TABLE history(
 revision INTEGER PRIMARY KEY, key TEXT NOT NULL, value TEXT NOT NULL,
 paused INTEGER NOT NULL, source TEXT NOT NULL, event TEXT NOT NULL,
 created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX by_rule ON history(key, revision DESC);
CREATE TABLE current(key TEXT PRIMARY KEY, revision INTEGER UNIQUE REFERENCES history);
CREATE TABLE requests(id TEXT PRIMARY KEY, fingerprint TEXT);
CREATE TABLE affected(id TEXT REFERENCES requests, key TEXT, PRIMARY KEY(id,key));
CREATE INDEX by_key ON affected(key);
CREATE TABLE feedback(id TEXT, key TEXT, label TEXT, features TEXT, PRIMARY KEY(id,key));
