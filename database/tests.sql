-- À exécuter sur un schéma de test vide initialisé, avec ON_ERROR_STOP=1.
-- Les exceptions attendues sont distinguées des échecs de test (assert_failure).
BEGIN;
SET LOCAL plpgsql.check_asserts = on;
DO $$
DECLARE
    admin_id uuid;
    reader_id uuid;
    a uuid;
    b uuid;
    c uuid;
    n uuid;
    other_n uuid;
    copy1 uuid;
    copy2 uuid;
    loan uuid;
    first_r uuid;
    second_r uuid;
    closed_day date := date_trunc('week', current_date)::date + 7;
    stats record;
BEGIN
    INSERT INTO utilisateur(email, mot_de_passe_hash, role)
    VALUES ('admin@example.invalid','test','ADMIN') RETURNING id INTO admin_id;
    INSERT INTO utilisateur(email, mot_de_passe_hash)
    VALUES ('lecteur@example.invalid','test') RETURNING id INTO reader_id;
    PERFORM set_config('app.acteur_id', reader_id::text, true);
    BEGIN
        INSERT INTO jour_fermeture(jour, libelle, modifie_par) VALUES (closed_day,'Inventaire',admin_id);
        ASSERT false, 'Usurpation du rôle administrateur';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    PERFORM set_config('app.acteur_id', admin_id::text, true);
    INSERT INTO jour_fermeture(jour, libelle) VALUES (closed_day,'Inventaire');
    ASSERT (SELECT modifie_par = admin_id FROM jour_fermeture WHERE jour = closed_day);
    ASSERT fn_prochain_jour_ouvre(closed_day) = closed_day + 1;
    ASSERT EXISTS (SELECT 1 FROM journal_audit WHERE acteur_id = admin_id AND entite = 'jour_fermeture');

    PERFORM set_config('app.acteur_id', reader_id::text, true);
    BEGIN
        UPDATE jour_fermeture SET libelle = 'Refus attendu' WHERE jour = closed_day;
        ASSERT false, 'Modification par un lecteur';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    PERFORM set_config('app.acteur_id', admin_id::text, true);

    INSERT INTO adherent(numero_carte,nom,prenom,type,email,date_validite)
    VALUES ('A','Test','A','ETUDIANT','a@example.invalid',current_date+90) RETURNING id INTO a;
    INSERT INTO adherent(numero_carte,nom,prenom,type,email,date_validite)
    VALUES ('B','Test','B','ETUDIANT','b@example.invalid',current_date+90) RETURNING id INTO b;
    INSERT INTO adherent(numero_carte,nom,prenom,type,email,date_validite)
    VALUES ('C','Test','C','ETUDIANT','c@example.invalid',current_date+90) RETURNING id INTO c;
    INSERT INTO notice(titre) VALUES ('Titre A') RETURNING id INTO n;
    INSERT INTO notice(titre) VALUES ('Titre B') RETURNING id INTO other_n;
    INSERT INTO exemplaire(code_exemplaire, notice_id) VALUES ('TEST-A',n) RETURNING id INTO copy1;
    INSERT INTO exemplaire(code_exemplaire, notice_id) VALUES ('TEST-B',other_n) RETURNING id INTO copy2;
    BEGIN
        INSERT INTO reservation(adherent_id, notice_id) VALUES (b,n);
        ASSERT false, 'Titre disponible réservé';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    INSERT INTO pret(adherent_id, exemplaire_id, date_echeance)
    VALUES (a,copy1,current_date+1) RETURNING id INTO loan;
    INSERT INTO pret(adherent_id, exemplaire_id, date_echeance) VALUES (a,copy2,current_date+1);
    ASSERT fn_alertes_echeances(current_date) = 2, 'Deux prêts, deux rappels';
    ASSERT fn_alertes_echeances(current_date) = 0, 'Relance en double';
    ASSERT (SELECT count(DISTINCT empreinte) FROM notification WHERE adherent_id = a) = 2;
    BEGIN
        INSERT INTO sanction(adherent_id,pret_id,type,motif,date_fin) VALUES (b,loan,'RETARD','Test',current_date);
        ASSERT false, 'Sanction du mauvais emprunteur';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    INSERT INTO sanction(adherent_id,type,motif,date_fin) VALUES (a,'AUTRE','Décision manuelle',current_date);
    INSERT INTO reservation(adherent_id,notice_id,date_demande)
    VALUES (b,n,now()-interval '2 hours') RETURNING id INTO first_r;
    INSERT INTO reservation(adherent_id,notice_id,date_demande)
    VALUES (c,n,now()-interval '1 hour') RETURNING id INTO second_r;
    BEGIN
        UPDATE reservation SET statut='PRETE',exemplaire_id=copy1,date_expiration=now()+interval '1 hour' WHERE id=first_r;
        ASSERT false, 'Affectation d’une copie prêtée';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    PERFORM fn_enregistrer_retour('TEST-B');
    BEGIN
        UPDATE reservation SET statut='PRETE',exemplaire_id=copy2,date_expiration=now()+interval '1 hour' WHERE id=first_r;
        ASSERT false, 'Copie d’une autre notice';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    PERFORM fn_enregistrer_retour('TEST-A');
    ASSERT (SELECT statut='PRETE' AND exemplaire_id=copy1 FROM reservation WHERE id=first_r);
    ASSERT EXISTS (SELECT 1 FROM notification WHERE adherent_id=b AND contenu LIKE '%Titre A%');
    BEGIN
        UPDATE reservation SET statut='PRETE',exemplaire_id=copy1,date_expiration=now()+interval '1 hour' WHERE id=second_r;
        ASSERT false, 'Double attribution';
    EXCEPTION WHEN raise_exception OR unique_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO pret(adherent_id,exemplaire_id) VALUES (c,copy1);
        ASSERT false, 'Retrait par un autre lecteur';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    BEGIN
        UPDATE reservation SET statut='RETIREE' WHERE id=first_r;
        ASSERT false, 'Retrait déclaré sans prêt';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    BEGIN
        UPDATE exemplaire SET statut='RETIRE' WHERE id=copy1;
        ASSERT false, 'Retrait du fonds pendant une attribution';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    UPDATE reservation SET statut='ANNULEE' WHERE id=first_r;
    ASSERT (SELECT statut='PRETE' AND exemplaire_id=copy1 FROM reservation WHERE id=second_r);
    INSERT INTO pret(adherent_id,exemplaire_id) VALUES (c,copy1);
    ASSERT (SELECT statut='RETIREE' FROM reservation WHERE id=second_r);
    ASSERT NOT fn_exemplaire_disponible(copy1);
    SELECT * INTO stats FROM fn_statistiques_periode(current_date-1,current_date) WHERE jour=current_date;
    ASSERT stats.nb_prets=3 AND stats.cumul_prets=3 AND stats.nb_retours=2 AND stats.nb_adherents_actifs=2;
    ASSERT (SELECT nb_prets=0 FROM fn_statistiques_periode(current_date-1,current_date-1));
    ASSERT (SELECT sum(nb_reservations)=2 FROM fn_statistiques_periode(current_date-2,current_date+1));
    -- Un retour tardif reste visible dans la série historique des retards.
    INSERT INTO pret(adherent_id,exemplaire_id,date_pret,date_echeance)
    VALUES (b,copy2,current_date-6,current_date-3) RETURNING id INTO loan;
    PERFORM fn_enregistrer_retour('TEST-B',admin_id,current_date-1);
    ASSERT (SELECT count(*)=1 FROM sanction WHERE pret_id=loan AND adherent_id=b AND type='RETARD');
    ASSERT EXISTS (SELECT 1 FROM notification WHERE adherent_id=b AND type='SANCTION_RETARD' AND contenu LIKE '%Titre B%');
    ASSERT (SELECT nb_retards=1 FROM fn_statistiques_periode(current_date-2,current_date-2));
    ASSERT (SELECT nb_retards=0 AND nb_retours=1 FROM fn_statistiques_periode(current_date-1,current_date-1));
    ASSERT (SELECT cumul_prets=4 FROM fn_statistiques_periode(current_date-6,current_date) WHERE jour=current_date);
    -- Une déclaration de perte clôture le prêt sans compter un retour physique.
    UPDATE pret SET statut='PERDU', date_retour=current_date WHERE exemplaire_id=copy1 AND statut='EN_COURS';
    ASSERT EXISTS (SELECT 1 FROM notification WHERE adherent_id=c AND type='DOCUMENT_PERDU' AND contenu LIKE '%Titre A%');
    ASSERT (SELECT nb_retours=2 FROM fn_statistiques_periode(current_date,current_date));
END $$;
ROLLBACK;
