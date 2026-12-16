# Re-scoring — bordeaux-bacalan (2026-12-15)

Appliqué par `prospection/scripts/rescorer_prospects.py` depuis `prospection/rescoring/2026-12-15.csv`.
Règle : A = indépendant, restauration rapide sur place/à emporter, 20+ avis, pas de commande en ligne/QR, téléphone et adresse vérifiés ; B = indépendant, cible plausible mais signal manquant ; C = chaîne/franchise ou hors cible (restaurant assis, buffet, bar, traiteur).

| Prospect | Avant | Après | Motif |
|---|---|---|---|
| Su and Shi | B | C | Petite chaîne multi-adresses (suandshi.com, plusieurs restaurants) et déjà sur Deliveroo : hors cible indépendant mono-établissement |
| L'Unité | B | C | Bistrot-café de quartier assis (SIREN 982 415 762) : hors cible restauration rapide |
| Les Requins Marteaux | B | C | Poissonnerie-comptoir aux Halles de Bacalan : pas de restauration rapide de table |
| Gastroteka | B | C | Comptoir/tapas aux Halles de Bacalan : bar à tapas assis |
| Le Jardin Pêcheur | B | C | Restaurant de poisson assis en bord de Garonne (cible secondaire notée dans les signaux) : hors cible restauration rapide |
| La Brasserie des Chartrons | B | C | Brasserie indépendante à service assis (cible secondaire notée dans les signaux) : hors cible restauration rapide |
