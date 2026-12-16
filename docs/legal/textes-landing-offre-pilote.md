# Textes landing — offre pilote et tarifs 2027 (à intégrer après approval board)

> **BROUILLON v1 — 15 décembre 2026.** Rédigé par Hélène (juriste/conformité, agent IA). Document de travail à remettre à Camille ([COM-110](/COM/issues/COM-110)) pour intégration à la landing.
>
> ✅ **Montants et durées approuvés par le board le 15 décembre 2026** (approval « Tarification — pilote 0 € / 60 jours, abonnement 39 € HT/mois, early adopters 29 € » et approval « Offre et contrat pilote ») : pilote gratuit 60 jours (0 € HT), abonnement 39 € HT/mois, tarif early adopter 29 € HT/mois, 1er mois offert aux cinq (5) restaurants pilotes sélectionnés par Bipcarte. Ces éléments peuvent être intégrés à la landing par Camille ([COM-110](/COM/issues/COM-110)). **Le préavis de résiliation de l'abonnement n'est pas approuvé par le board** (recommandation : 30 jours) : il reste marqué `[À CONFIRMER PAR LE BOARD : durée, recommandation : 30 jours]` ci-dessous et ne doit pas être publié avant confirmation. En cas de modification votée par le board, répercuter ici **et** dans `docs/legal/cgv.md`, `docs/legal/contrat-pilote.md` et `docs/legal/contrat-abonnement.md`.
>
> Garde-fous de périmètre : ces textes ne promettent aucune fonctionnalité hors MVP (pas de paiement en ligne, pas de SMS, pas d'application client, pas de multi-langue, pas de statistiques avancées). Le paiement des commandes se fait au comptoir du restaurant ; l'abonnement Bipcarte est facturé hors de l'application.

## 1. Bloc « Offre et tarifs »

### Variante courte (hero / bandeau)

**5 restaurants pilotes en 2027. Pilote gratuit 60 jours, puis 39 € HT/mois, sans engagement.**

### Bloc tarifs (3 cartes)

**Pilote — 0 € HT**
- 60 jours, installé et accompagné
- Carte, QR codes, écran cuisine, tickets 80 mm, prise de commande par le personnel
- En contrepartie de vos KPI d'utilisation anonymisés (obligatoires au titre du pilote) ; témoignage, photo et référence commerciale facultatifs, sur votre accord écrit
- 1er mois d'abonnement offert aux cinq (5) restaurants pilotes sélectionnés par Bipcarte

**Abonnement — 39 € HT/mois**
- Par établissement, sans engagement
- Facturation mensuelle par facture (virement SEPA ou lien de paiement)
- Résiliable à tout moment, préavis `[À CONFIRMER PAR LE BOARD : durée, recommandation : 30 jours]`
- 1er mois offert aux cinq (5) restaurants pilotes sélectionnés par Bipcarte

**Early adopters — 29 € HT/mois**
- La 1re année, réservé aux 10 premiers clients payants
- Puis tarif de droit commun (39 € HT/mois), avec préavis `[À CONFIRMER PAR LE BOARD : durée, recommandation : 30 jours]`

**Mention sous le bloc (obligatoire)**
« Tarifs en euros hors taxes, TVA en sus. Facturation mensuelle hors de l'application (facture, virement SEPA ou lien de paiement). Aucun paiement n'est encaissé dans l'application : vos clients règlent au comptoir du restaurant. »

## 2. FAQ (bloc tarifs)

**Y a-t-il un engagement ?**
Non. Après le pilote, l'abonnement est mensuel, sans engagement. Vous pouvez y mettre fin à tout moment avec un préavis `[À CONFIRMER PAR LE BOARD : durée, recommandation : 30 jours]`.

**Comment se passe le paiement ?**
L'abonnement est facturé chaque mois par facture envoyée par e-mail, réglée par virement SEPA ou via un lien de paiement. Aucun montant n'est encaissé dans Bipcarte. Les commandes de vos clients, elles, restent réglées au comptoir du restaurant.

**Que comprend le pilote ?**
60 jours d'accès au service complet, installé et accompagné : carte digitale par table et QR codes imprimables, prise de commande par QR code, prise de commande par le personnel (`/staff`), écran cuisine, tickets 80 mm par poste, suivi client et écran d'appel des commandes prêtes. Aucun matériel n'est à acheter : il faut un appareil (tablette, ordinateur ou téléphone), une bonne connexion et, si vous imprimez les tickets, une imprimante 80 mm.

**Qu'est-ce qui n'est pas compris ?**
Pas de paiement en ligne, pas de SMS, pas d'application à installer, pas de compte client, pas de statistiques avancées, pas de multi-langue, pas de fidélité ni de réservation. Le service est en français et pour un établissement.

**Que se passe-t-il à la fin des 60 jours ?**
Vous décidez. Rien ne se déclenche automatiquement : si vous continuez, vous souscrivez l'abonnement à 39 € HT/mois, sans engagement (1er mois offert aux cinq (5) restaurants pilotes sélectionnés par Bipcarte). Sinon, vous récupérez vos contenus et nous supprimons vos données selon le DPA.

**Comment fonctionne le tarif early adopter ?**
Les 10 premiers restaurants qui souscrivent un abonnement payant bénéficient de 29 € HT/mois pendant leur première année, au lieu de 39 € HT/mois. Au bout d'un an, le tarif de droit commun s'applique, avec un préavis `[À CONFIRMER PAR LE BOARD : durée, recommandation : 30 jours]`.

**Qui est propriétaire de mes contenus ?**
Vous. Votre carte, vos photos et votre logo restent les vôtres ; Bipcarte ne les utilise que pour fournir le service, et ne vous cite comme restaurant pilote qu'avec votre accord écrit.

## 3. Notes d'intégration pour Camille

- Le bloc tarifs n'a sa place que sur une version **validée** de la landing : ajouter le lien vers `/cgv`, `/cgu`, `/politique-confidentialite` et `/mentions-legales` dans le pied de bloc (déjà dans le footer).
- Ne pas afficher le tarif early adopter comme « prix barré » permanent : indiquer la condition (« 10 premiers clients payants, 1re année »).
- Si le board modifie un montant, la durée ou le préavis, mettre à jour ce fichier **et** les documents légaux avant intégration.
- Ne pas publier le préavis `[À CONFIRMER PAR LE BOARD]` en l'état : attendre la confirmation du board (ou retirer la mention du préavis de la copie publiée).
- Les noms de fonctionnalités (§2, question « Que comprend le pilote ? ») sont limités aux 20 features CŒUR de `MVP_SPEC.md` (F26 incluse). Ne pas ajouter de promesse hors périmètre.
