# Kit pilotes 2027 — 24 prospects A (Bipcarte)

Préparé par Léon le 15/12/2026 pour COM-132 (« 5 pilotes au 15/01/2027 —
contacter les 24 prospects A et obtenir 5 signatures »). Objectif jalon 1 :
5 restaurants pilotes signés au 10/01/2027 et en service au 15/01/2027.

## Contenu

| Fichier | Rôle |
|---|---|
| `contacts-24A.md` | Les 24 prospects A des 3 communes, ordre d'appel du plan COM-88 §4, canaux vérifiés (téléphone, e-mail pro, Instagram), sources et limites. |
| `messages-24A.md` | Messages J0 prêts à envoyer : e-mail personnalisé pour les 7 prospects avec e-mail pro vérifié, DM Instagram pour Gajac Pizza, script d'appel 30 s + questions de qualification pour les 16 prospects joignables seulement par téléphone (appel côté board). |
| `offres-5-pilotes.md` | **Offres pilotes finalisées** (15/12/2026, tarification approuvée) pour les 5 prospects prioritaires du plan COM-88 §4 : Erkan Kebab, Costa Kebab, Bazlama, Ness Tacos, French Naan — 60 jours offerts, puis 39 € HT/mois (1er mois offert, early adopter 29 € la 1re année), contreparties, e-mail/DM/scénarios d'appel prêts. |
| `../saint-medard-en-jalles/kit-approche.md` | Kit outbound COM-112 (séquence J+3/J+7/J+14, cadre Hostinger + approbation Paperclip / verrou COM-145, argumentaire, démo « Kebab du Coin »). |
| `../scripts/maj_pipeline.py` | Mini-CRM : `pipeline.md` des 3 communes mis à jour. |

## État au 15/12/2026 — ce qui est fait / ce qui bloque

**Fait aujourd'hui**
- 24 prospects A identifiés (14 Saint-Médard-en-Jalles, 7 Bordeaux Bacalan,
  3 Bordeaux Ginko) et ordonnés selon le plan COM-88 §4.
- Canaux de contact vérifiés sur les sites officiels : **7 e-mails
  professionnels**, **5 comptes Instagram publics**, le reste au téléphone.
- Messages J0 personnalisés rédigés pour les 24 (signaux réels et sourcés,
  aucune promesse hors 20 features CŒUR, aucun prix, mention STOP).
- `suivi-prospects.csv` des 3 communes : note de canal + prochaine action datée
  au 16/12/2026 sur les 24 lignes A, statut `a_appeler` inchangé (aucun contact
  réel n'a été effectué), `pipeline.md` régénéré.

**Blocages vérifiés le 15/12/2026 (aucun envoi ni appel possible côté agent)**
1. **Lien démo `[LIEN_DEMO]` non vérifié** : `https://staging.bipcarte.fr/`
   répond 200 et affiche un formulaire « Je veux une démo », mais aucune URL de
   démo autonome « Kebab du Coin » sans login n'est publiée (COM-108 et COM-109
   sont `cancelled`, remplacés par le tunnel COM-128 à COM-131 encore `blocked`,
   et COM-110 est `blocked`). Interdit d'inventer le lien ou de laisser
   `staging.bipcarte.fr` sans vérifier qu'il ouvre la démo.
2. **Envoi e-mail non opérationnel** : DNS de `bipcarte.fr` vérifié aujourd'hui
   (MX Hostinger, SPF, DMARC `p=none` présents ; DKIM `default._domainkey`
   absent), mais l'envoi via Hostinger Mail API (COM-121) est encore `in_progress`
   et COM-112/COM-113 sont `blocked`. **Aucun envoi direct** : chaque message suit
   `prospection/PROTOCOLE_ENVOI_EMAILS.md` (brouillon dans `demo@bipcarte.fr` via
   l'API Hostinger Mail + carte d'approbation Paperclip humaine par message) et le
   verrou global COM-145 (`outbound-gel.json` gelé + `autorisation-envoi.json`
   requis, refus par défaut).
3. **Appels téléphone** : réservés au board (15 min/jour, créneaux creux
   14h30–16h30 ou après 21h30), pas d'appel Léon (cadre COM-112).
4. **Contrat pilote** : champs `[À COMPLÉTER PAR LE BOARD]` encore vides
   (identité éditeur, conditions financières, durée) — attente de la raison
   sociale/SIREN/siège de Bipcarte (COM-140) et de la finalisation du contrat
   (COM-134) ; COM-111 `blocked`. Les approvals tarification (06f52cd3), budget
   2027 (068fa4c9) et offre/contrat pilote (e1985586) sont **approuvées** depuis
   le 15/12/2026 ; l'approval Brevo (00787634) est approuvée mais le cadrage
   d'envoi en vigueur reste Hostinger + Paperclip / verrou COM-145.
5. **Installations** : l'agent Onboarding & Support est approuvé (embauche),
   mais aucune installation ne peut être planifiée sans pilote signé.

**Résultat de la journée** : 0 contact envoyé, 0 RDV, 0 signature (contre 5
pilotes signés attendus au 10/01/2027). Le chemin critique est le lien démo
vérifié + la boîte d'envoi + les 7 e-mails prêts à partir dès déblocage.

## Prochaine étape (dès que le board débloque)

1. Théo/board fournit l'URL exacte de la démo (ou active le tunnel T1–T4) et
   confirme que `demo@bipcarte.fr` envoie/reçoit.
2. Remplacer `[LIEN_DEMO]` dans `messages-24A.md`, puis pour chaque message créer
   un brouillon Hostinger dans `demo@bipcarte.fr` et le soumettre à une carte
   d'approbation Paperclip (`PROTOCOLE_ENVOI_EMAILS.md`, verrou COM-145) avant
   envoi des 7 e-mails J0 (Erkan Kebab, Le Foody, Aloha Pizza, La Casa di Stefano,
   Comptoir des Cocottes, Ed Motors, L'Effet Mer) + le DM Gajac Pizza.
3. Passer les 7 + 1 lignes en `contacte_email` / `email` (ou `instagram_dm`),
   `date_dernier_contact` = jour J, `date_prochaine_action` = J+3, relancer
   `maj_pipeline.py`.
4. Board : 15 min/jour d'appels sur les tél. listés dans `contacts-24A.md`
   (commencer par Costa Kebab, Bazlama, Ness Tacos, Crousty Burger, La Baraka,
   Darawok, Chihiro).
5. Dès une réponse positive : statut `appele` puis `rdv`/`demo`, et demander les
   coordonnées pour l'envoi du contrat pilote (parcours COM-111).

### Mise à jour 15/12/2026 — tarification approuvée

L'offre est désormais chiffrée (`offres-5-pilotes.md`) : 60 jours offerts puis
39 € HT/mois sans engagement, 1er mois offert, early adopters 29 € HT/mois la 1re
année, contreparties KPI/témoignage/référence/interview J+30. Aucun envoi n'a encore
été effectué : l'e-mail Erkan Kebab attend l'ouverture de la boîte d'envoi et les 4
appels (Costa, Bazlama, Ness, French Naan) restent côté board.

## Mise à jour du suivi

```bash
python3 prospection/scripts/maj_pipeline.py --commune saint-medard-en-jalles
python3 prospection/scripts/maj_pipeline.py --commune bordeaux-bacalan
python3 prospection/scripts/maj_pipeline.py --commune bordeaux-ginko
```

Ne jamais marquer une ligne `contacte_email`/`appele` sans contact réel : chaque
donnée garde sa `source_url` et sa date de vérification.
