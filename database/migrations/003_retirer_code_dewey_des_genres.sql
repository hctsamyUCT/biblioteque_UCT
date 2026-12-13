-- F-CAT-01 et F-CAT-05 : les genres servent aux filtres du catalogue.
-- Les codes de classement utilisés en rayon restent dans la cote de la notice.
BEGIN;

ALTER TABLE genre DROP COLUMN code_dewey;

COMMIT;
