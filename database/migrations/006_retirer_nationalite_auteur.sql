-- F-CAT-08 : simplifier la fiche auteur.
BEGIN;

ALTER TABLE auteur DROP COLUMN nationalite;

COMMIT;
