-- F-ADM-01 et NF-SEC-04 : retirer l’indicateur des comptes.
BEGIN;

ALTER TABLE utilisateur DROP COLUMN mfa_actif;

COMMIT;
