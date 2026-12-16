# Leviers de bouche-à-oreille — proposition au board (COM-137)

Rédigé le 15/12/2026 par Léon. Objectif : **50 clients actifs/payants au 31/03/2027** (SOURCE : COM-88 / COM-137).
Document de **proposition** : rien n'est activé avant décision du board (tarif et durée du mois offert ne sont pas
définis dans `MVP_SPEC.md` / `decisions.json`, donc ce sont des décisions commerciales à prendre, pas des features).

**Mise à jour du 15/12/2026 (réponses du board à la carte de questions COM-137)** : la grille tarifaire est actée dans
COM-134 (`docs/legal/contrat-abonnement.md` art. 4) — **39 € HT/mois de droit commun**, **29 € HT/mois early adopter
pendant 12 mois (10 premiers restaurants abonnés payants)**, **1er mois offert pour les 5 restaurants pilotes COM-88**.
Le levier parrainage ci-dessous s'appuie désormais sur cette grille ; restent à trancher les conditions anti-abus et
la personne qui applique la remise. **Tout élément tarifaire ou commercial de ce document reste une proposition
soumise à l'accord écrit du board (label `board-approval-needed`) : rien n'est appliqué ni communiqué sans ce feu vert.**

Contrainte de périmètre : **aucune promesse hors des 20 features CŒUR** (pas de fidélité/CRM F37, pas de parrainage
in-app, pas d'avis Google automatisé F38, pas de réservation F36, pas de site click & collect F35). Les 3 leviers
ci-dessous sont **100 % commerciaux et manuels** : ils ne nécessitent aucun développement produit.

## Le calcul à tenir (rappel)

- 15 semaines entre le 15/12/2026 et le 31/03/2027 → **3,3 clients/semaine** en moyenne.
- À 25 contacts/semaine, cela fait 375 contacts → **taux contact → client requis ≈ 13 %**.
- La base compte (au 16/12/2026, 6 communes) **254 établissements**, dont **131 actifs** et
  **72 actionnables joignables** (A+B avec téléphone ou email professionnel vérifié) ; 9 contacts en pause
  (incident du 15/12, aucune relance). L'extension continue (objectif 200 actionnables = 8 semaines de cadence).
- Conséquence : sans extension de la base et sans bouche-à-oreille, le tunnel ne peut pas atteindre 50 clients. Les
  leviers ci-dessous relâchent la pression sur le haut du tunnel.

## Levier 1 — Parrainage restaurant (1 mois offert au parrain et au filleul)

**Mécanique proposée (manuelle, sans produit)** : un restaurant client recommande un confrère indépendant de sa
commune ou d'une commune voisine. Quand le filleul **signe** (et non au simple rendez-vous), le parrain et le filleul
reçoivent **1 mois d'abonnement offert**. L'attribution se fait à la main : compte rendu dans `suivi-prospects.csv`,
champ `levier` = « Parrainage par <Nom du parrain> », et remise appliquée sur la facture par le board.

**Valeur du mois offert (grille COM-134, 15/12/2026)** : 1 mois à 0 € HT au lieu du tarif en cours, soit **39 € HT**
au tarif de droit commun, ou **29 € HT** si le restaurant est early adopter (10 premiers abonnés payants, tarif
maintenu 12 mois à compter de la 1re facture d'abonnement). Le coût total du levier = 2 mois offerts par parrainage
(parrain + filleul) × tarif en cours, à tracer au cas par cas.

**Questions restant à trancher par le board** :
1. **Résolu** — prix mensuel de référence : validé dans COM-134 (39 € HT/mois ; early adopter 29 € HT/mois 12 mois).
2. Les 5 pilotes COM-88 ont déjà **1er mois d'abonnement offert** (art. 4.3 du contrat d'abonnement) : si un pilote
   parraine, le mois de parrainage s'ajoute-t-il à ce 1er mois offert ou le remplace-t-il ? (proposition : il
   s'ajoute, 1 mois offert par parrainage signé, plafonné à 1 par mois.)
3. Conditions anti-abus : filleul = nouvel établissement (pas déjà dans la base), 1 parrainage rémunéré par parrain
   et par mois, pas de parrainage d'une même adresse.
4. Qui applique la remise sur facture (board / Onboarding & Support) et où c'est tracé.

**Indicateurs à suivre** : nombre de parrainages déclenchés, taux parrainage → démo → signature, coût total
(mois offerts × prix), part des signatures issues du parrainage.

**Quand le proposer** : dès la 1re mise en service (pilote), pas avant — un restaurant qui n'a pas encore utilisé
Bipcarte en service réel n'a pas envie de parrainer. Script court à placer au J+30 (voir levier 2).

## Levier 2 — Demande de témoignage à J+30

**Mécanique proposée** : à **J+30 après la mise en service** (premier service réel), demander au gérant :
un témoignage court (3-4 phrases, texte ou vocal), son accord pour citer le nom du restaurant, et éventuellement
une photo de la salle / d'une table avec le QR. Aucun produit requis : collecte manuelle (téléphone, email, WhatsApp),
stockage dans un dossier `prospection/temoignages/` à créer.

**Script (30 s, appel ou email)** : « Bonjour <Prénom>, cela fait un mois que Bipcarte tourne chez vous. Trois
questions rapides : qu'est-ce qui a le plus changé au rush ? un chiffre ou une anecdote ? est-ce que je peux citer
<Nom du resto> dans nos échanges avec d'autres restos de la métropole ? »

**Usage** : preuve sociale pour les appels suivants (reprendre une phrase dans l'accroche), et base pour la page
témoignages du site. **Pas** d'avis Google automatisé (F38 hors périmètre) : au mieux, demander au gérant s'il veut
bien copier son texte lui-même.

**Questions à trancher par le board** : contrepartie éventuelle (aucune / 15 jours offerts à 29 € ou 39 € HT selon
la grille COM-134 / autre) ; qui relance le J+30 (Léon ou Onboarding & Support — le suivi de la mise en service
appartient à Onboarding & Support).

**Indicateurs** : nombre de témoignages obtenus / clients en service depuis 30 jours ; taux de réutilisation des
témoignages dans les appels ; évolution du taux contact → RDV après introduction de la preuve sociale.

## Levier 3 — Partenariats locaux

**Cibles priorisées** :
1. **Imprimeurs et graphistes locaux** (Saint-Médard-en-Jalles, Bordeaux Bacalan / Ginko) : ils fournissent déjà
   cartes de visite, cartes menus, stickers et PLV. Proposition : Bipcarte leur laisse **la planche de QR codes A4
   (F32)** à imprimer ou à proposer dans leur offre « resto » ; en échange ils parlent de Bipcarte à leurs clients
   restaurateurs. Coût direct : 0 € (juste le PDF F32 déjà produit par l'app).
2. **Comptables et experts-comptables** des communes ciblées (cabinet qui suit des fast-foods indépendants) :
   même logique — relation prescripteur, 1 réunion / 1 mailer, sans commission tant que le board ne l'a pas décidé.
3. **Fournisseurs et grossistes** (boissons, pains, emballages, frites, sauces) qui livrent les kebabs / burgers /
   tacos de la zone : leurs commerciaux voient tous les gérants chaque semaine. Proposition : carte de visite Bipcarte
   laissée par le fournisseur, ou un « café-démo » chez un client pilote.
4. **Institutions locales** : CCI Bordeaux-Gironde, Union des Métiers et des Industries de l'Hôtellerie (UMIH),
   associations de commerçants / zones commerciales (Bordeaux Lac, Saint-Médard centre) — présence à une réunion,
   pas de stand payant sans accord du board.

**Méthode** : 2 partenaires contactés par semaine (hors quota des 25 contacts restaurants), tracés dans un fichier
`prospection/partenaires.csv` à créer si le board valide. Aucune dépense sans approval.

**Questions à trancher par le board** : commission de prescription (oui/non, montant) ; autorise-t-on la mention
« en partenariat avec <imprimeur> » sur la planche QR ; qui signe les accords (board ou Léon).

**Indicateurs** : partenaires contactés / actifs, prospects apportés par partenaire, taux de signature, coût par client.

## Ce que je propose de faire cette semaine, si le board valide

1. Ajouter au suivi une colonne `origine` (froid / parrainage / partenaire) pour que le tunnel puisse être attribué
   proprement — modification de `suivi-prospects.csv` + `maj_pipeline.py`, sans toucher au produit.
2. Préparer la liste des 5 imprimeurs et 3 cabinets comptables des 3 communes cibles (le nom reste à vérifier).
3. Mettre le script de demande de témoignage J+30 dans le parcours d'installation, côté Onboarding & Support.

## Ce que ces leviers ne changent pas

- Pas de fonctionnalité de parrainage dans l'app (F37 fidélité rejetée du MVP) : tout est manuel et tracé dans les CSV.
- Pas de promesse sur le nombre de signaux d'avis, de réservation ou de commande en ligne : la commande à table par
  QR reste la seule promesse produit (20 features CŒUR).
