ALTER TABLE games ADD COLUMN difficulte VARCHAR(20), ADD COLUMN recrue JSONB;

UPDATE games SET difficulte = 'NORMAL' WHERE mode = 'HISTOIRE';
