ALTER TABLE games ADD COLUMN mode VARCHAR(20) NOT NULL DEFAULT 'SURVIE';

-- Seul ce statut identifiait une mission terminée avec certitude.
UPDATE games SET mode = 'HISTOIRE' WHERE status = 'MISSION_ACCOMPLIE';
