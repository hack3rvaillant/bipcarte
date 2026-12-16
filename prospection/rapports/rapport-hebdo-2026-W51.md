# Rapport hebdomadaire de prospection — 2026-W51

Semaine du 2026-12-14 au 2026-12-20 · date de référence : 2026-12-15 (option `--today`, par défaut la date du jour) · écrit par `prospection/scripts/cadence_hebdo.py` (objectif COM-137 : 25 contacts/semaine, 50 clients au 31/03/2027).

> **CADENCE GELÉE** — aucun contact ni envoi tant que le board n'a pas levé le gel (`prospection/outbound-gel.json`, depuis le 2026-12-15) : Envois du 2026-12-15 partis sans approbation du board et alors que le produit n'est pas prêt. Aucun nouvel envoi, aucune relance, aucun appel de prospection tant que le board n'a pas levé le gel explicitement.

## 1. Tunnel hebdomadaire

- Contacts réalisés cette semaine : **0 / 25**
- Prospects actifs dans la base : **131** — dont joignables hors pause (téléphone ou email) : **63**
- Prospects en pause (`en_pause`, aucune relance) : **9**

| Étape | Cumul | Taux |
|---|---:|---:|
| Contactés (appelés / email envoyés) | 0 | 0.0 % |
| RDV obtenus | 0 | 0.0 % |
| Démos faites | 0 | 0.0 % |
| Signatures | 0 | 0.0 % |
| Payants (1re facture encaissée) | à renseigner par le board | — |

Conversion : contact → RDV — · RDV → démo — · démo → signature —

## 2. Contacts réalisés cette semaine

_Aucun contact réalisé cette semaine._

### Prospects en pause — aucune relance (9)

Décision board du 2026-12-15 (interaction `eb8128a3-f52b-480a-9bd5-1e660256d291`) : **ne rien renvoyer** aux établissements contactés le 15/12. Statut `en_pause`, aucune date de relance, aucune action planifiée.

| Commune | Nom | Score | Téléphone | Email | Date de pause |
|---|---|---|---|---|---|
| Bordeaux Bacalan | Ed Motors | A | 06 37 23 48 53 | contact@ed-motors.com | 2026-12-15 |
| Bordeaux Bacalan | Boulangerie Honoré | B | 05 56 84 99 67 | contact@artisan-honore.fr | 2026-12-15 |
| Bordeaux Bacalan | Boulangerie B3 | B | 05 56 50 15 65 | contact@boulangerieb3.fr | 2026-12-15 |
| Bordeaux Bacalan | Alma | B | 06 37 17 30 08 | — | 2026-12-15 |
| Bordeaux Ginko | ETIENNE Coffee & Shop | B | 05 56 50 49 95 | contact@etienne-coffeeshop.com | 2026-12-15 |
| Eysines | Mondial Kebab | A | 05 56 57 64 86 | — | 2026-12-15 |
| Saint-Médard-en-Jalles | Aloha Pizza | A | 05 56 16 06 12 | contact@alohapizza.fr | 2026-12-15 |
| Saint-Médard-en-Jalles | Comptoir des Cocottes | A | 06 89 09 95 45 | contact@bouleris.fr | 2026-12-15 |
| Saint-Médard-en-Jalles | La Casa di Stefano | A | 05 56 28 87 54 | — | 2026-12-15 |

## 3. Plan des contacts restants de la semaine (objectif 25 — 0 restant(s))

Ordre : score A d'abord (appel « à chaud »), puis B joignables. Canal : appel pour les A, email 1-à-1 depuis `demo@bipcarte.fr` pour les B avec email public (0 dans ce plan). Chaque contact initial est suivi de relances à J+3, J+7 et J+14 (même canal, puis appel au J+14).

_Cadence gelée par le board : aucun contact planifié. Reprise uniquement après lever explicite du gel (go/no-go COM-31 du 2026-12-28, puis approbation du lot `prospection/envois/2026-12-28-plan-reprise.json`)._

## 4. Relances dues (J+3 / J+7 / J+14)

_Aucune relance due : aucun prospect contacté à ce jour (0 contact enregistré)._

## 5. Comment tenir la cadence

- Appels A « à chaud » (A = indépendant, 20+ avis, pas de QR) : dans les 15 min/jour dédiées par le board, script dans `prospection/saint-medard-en-jalles/kit-approche.md`.
- Emails 1-à-1 depuis `demo@bipcarte.fr` (jamais d'envoi groupé) : objet court, 1 question, **jamais de lien `staging.bipcarte.fr`** (environnement de test interne) ; la démo se montre en direct ou via une démo publique validée par le board.
- DM Instagram : uniquement si l'établissement a un compte public (colonne `instagram` encore vide → à compléter au fil de l'eau).
- Après chaque contact : renseigner statut, `date_dernier_contact`, canal, levier, objections, `prochaine_action` + `date_prochaine_action` dans `suivi-prospects.csv`, puis relancer `maj_pipeline.py --global`.

## 6. Limites et manques

- Base : 254 établissements recensés, 131 actifs, dont 63 joignables. Objectif 200 prospects actionnables : volume à étendre (communes voisines à recenser).
- Aucun email public n'a été inventé : la colonne `email` vient des sites officiels des établissements (`emails-collectes.md`).
- Une colonne « payants » (1re facture encaissée) n'existe pas encore dans `suivi-prospects.csv` : à ajouter avec le board pour fermer le tunnel.
