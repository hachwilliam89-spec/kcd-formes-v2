-- Joueurs invités (« Essayer sans compte ») : une ligne players sans email ni mot de
-- passe, jamais classée, effacée quand son jeton a expiré (voir GuestService).
ALTER TABLE players ADD COLUMN guest BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE players ALTER COLUMN email DROP NOT NULL;
ALTER TABLE players ALTER COLUMN password_hash DROP NOT NULL;
ALTER TABLE players ADD CONSTRAINT ck_players_credentials
    CHECK (guest OR (email IS NOT NULL AND password_hash IS NOT NULL));

-- Compter et retrouver les invités périmés sans parcourir tous les comptes.
CREATE INDEX idx_players_guest_created_at ON players (created_at) WHERE guest;

-- Effacer un joueur vérifie ces clés étrangères : sans index, chaque suppression
-- parcourrait toutes les parties.
CREATE INDEX idx_games_player ON games (player_id);
CREATE INDEX idx_games_castle ON games (castle_id);
CREATE INDEX idx_castles_player ON castles (player_id);
