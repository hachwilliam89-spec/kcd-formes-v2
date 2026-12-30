ALTER TABLE games ADD COLUMN dernier_bilan JSONB NOT NULL DEFAULT '[]'::jsonb;

-- V10 permet de retrouver la scène principale, mais pas de dater une chute ou un retour.
UPDATE games
SET dernier_bilan = CASE
    WHEN repliques ? 'defaite' THEN '["defaite"]'::jsonb
    WHEN repliques ? ('bilan_' || wave_number || '_garde') THEN jsonb_build_array('bilan_' || wave_number || '_garde')
    WHEN repliques ? ('bilan_' || wave_number) THEN jsonb_build_array('bilan_' || wave_number)
    ELSE '[]'::jsonb
END
WHERE mode = 'HISTOIRE';
