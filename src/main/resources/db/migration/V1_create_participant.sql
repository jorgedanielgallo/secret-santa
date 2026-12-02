CREATE TABLE participant (
    id UUID PRIMARY KEY,
    name VARCHAR(100) NOT NULL CHECK (btrim(name) <> ''),
    email VARCHAR(254) NOT NULL CHECK (btrim(email) <> ''),
    gift_wish VARCHAR(500) NOT NULL CHECK (btrim(gift_wish) <> ''),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX participant_email_unique ON participant (lower(email));
