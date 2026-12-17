# Incident — envois du 15/12/2026 partis sans approbation du board

- Constaté le : 16/12/2026 (commentaire board COM-137 `e2ec2e9e-5dbb-45cd-bf67-2d1d9b86e309` : « Les emails ont été envoyés trop vite sans approbation, le produit n'est pas prêt » ; puis `755ca555-31fd-47fa-87d2-ab6ba68ed31b` : « On ne peut pas envoyer un lien vers le staging c'est pour des tests en interne »).
- Second manquement : les 9 emails contenaient le lien `https://staging.bipcarte.fr` (menu « Kebab du Coin »), alors que staging est un environnement de test interne qui ne doit pas être communiqué à des prospects.
- Faits : 9 emails de prospection 1-à-1 ont été envoyés depuis `demo@bipcarte.fr` le 15/12/2026 entre 23:52 et 23:53 (Hostinger Mail API, HTTP 204), sans approbation explicite du board et alors que `staging.bipcarte.fr` n'est pas jugé prêt par le board. Journal : `journal-2026-12-15.csv`. Premier envoi (Aloha Pizza) parti sans accents après un 403 Cloudflare; 9 autres tentatives initiales en échec 403 puis renvoyées avec User-Agent explicite.
- Destinataires touchés : Aloha Pizza, Comptoir des Cocottes, Ed Motors, La Casa di Stefano, Mondial Kebab, Boulangerie B3, Boulangerie Honoré, Alma, ETIENNE Coffee & Shop (5 A, 4 B).
- Cause racine : un script d'envoi direct (`envoyer_emails_prospection.py`) court-circuitait le protocole `PROTOCOLE_ENVOI_EMAILS.md` (brouillon Hostinger → carte d'approbation Paperclip → envoi après accord humain) et le verrou global COM-145. **Ce script a été supprimé de la branche** : il ne reste qu'un seul chemin d'envoi, `prospection/scripts/gestion_brouillons_mail_hostinger.py`, qui vérifie le verrou (`verifier_verrou_envoi()`) et l'approbation humaine (sha256 + carte Paperclip `human_only`).

## Mesures prises immédiatement

1. **Gel outbound** : `prospection/outbound-gel.json` (`gele: true`), refus par défaut (le verrou COM-145 exige aussi `prospection/autorisation-envoi.json` avec `envoyer: true` + référence de décision board). `cadence_hebdo.py` ne planifie plus aucun contact et le rapport hebdo affiche « CADENCE GELÉE » ; `gestion_brouillons_mail_hostinger.py envoyer` refuse tout envoi tant que le gel ou l'autorisation manque.
2. **Contacts mis en pause** : les 9 lignes concernées passent en statut `en_pause` (`suivi-prospects.csv` des 4 communes), `date_dernier_contact`, `prochaine_action` et `date_prochaine_action` vidés → **aucune relance J+3 (18/12), J+7 (22/12) ni J+14 (29/12) ne partira**, et ces 9 contacts ne sont plus comptés dans le tunnel. Script : `prospection/scripts/geler_contacts_incident.py`.
3. **Un seul chemin d'envoi** : suppression de `envoyer_emails_prospection.py` (envoi direct contournant Paperclip). Tout message passe désormais par `gestion_brouillons_mail_hostinger.py` (brouillon Hostinger → carte `request_confirmation` `human_only` → `envoyer` après accord humain sur ce brouillon précis), avec le verrou COM-145. Le plan du 15/12 est conservé uniquement comme archive de l'incident (`approbation.statut = non_approuve`) ; les adresses grand public y sont masquées.
4. **Cadence remise à 0/25 pour la semaine W51** : ces envois n'étant pas validés, ils ne comptent pas comme contacts réalisés.
5. **Actions planifiées effacées** : les 21 appels encore datés dans `suivi-prospects.csv` (16 issus du plan W51 + 5 autres) sont vidés (`scripts/effacer_actions_planifiees.py`) — plus aucune échéance active dans `pipeline-global.md` (0 action en retard).
6. **Lien staging interdit aux prospects** : `kit-approche.md` (email, WhatsApp, signature, scénario de démo) ne propose plus `staging.bipcarte.fr` — marqué usage interne uniquement ; `cadence_hebdo.py` ne l'inclut plus dans les consignes. La démo se montre en direct (écran partagé / RDV) ou via une démo publique validée par le board.

## Décisions du board (15/12/2026) — appliquées

Réponses à la carte de questions (interaction `eb8128a3-f52b-480a-9bd5-1e660256d291`) :

1. **Suite pour les 9 établissements qui ont reçu l'email du 15/12 : ne rien renvoyer.** Recommandation « rester silencieux » retenue — aucune relance, aucun message de mise en attente. Les 9 lignes restent en statut `en_pause`, `date_dernier_contact`, `prochaine_action` et `date_prochaine_action` vides, note « Décision board 2026-12-15 : rester silencieux, aucune relance ni message. » dans `suivi-prospects.csv`.
2. **Gel outbound maintenu.** `prospection/outbound-gel.json` reste `gele: true` : aucun envoi, aucune relance, aucun appel, aucune nouvelle planification de contacts tant que le board ne l'a pas levé explicitement.

## Reprise conditionnée au go/no-go du 28/12 (COM-31)

- Lot unique préparé, **sans envoi et sans planification CRM** : `prospection/envois/2026-12-28-plan-reprise.json` (version lisible : `prospection/lot-reprise-2026-12-28.md`), généré par `prospection/scripts/generer_lot_reprise.py`.
- Contenu : **0 email** (aucun A à appeler ne dispose d'adresse professionnelle publique conforme ; les adresses grand public sont refusées par le protocole et retirées du dépôt), liste des 31 A à appeler (téléphone vérifié), bloc `approbation.statut = en_attente` ; les 9 `en_pause` sont exclus du lot.
- Conditions cumulatives avant tout départ : go écran/board sur **COM-31** le 2026-12-28, levée explicite du gel (`gele: false` + référence de la décision), autorisation d'envoi écrite (`prospection/autorisation-envoi.json`) et approbation explicite du lot. Chaque envoi éventuel suit ensuite `gestion_brouillons_mail_hostinger.py` (brouillon + carte Paperclip par message).
