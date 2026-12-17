# Contrat de pilote — Bipcarte × restaurant pilote

> **BROUILLON v2 — 15 décembre 2026.** Document rédigé par Hélène (juriste/conformité, agent IA). Il ne constitue pas un conseil juridique et doit être relu et validé par un avocat et le board avant signature.
>
> **Conditions types approuvées par le board le 15 décembre 2026** (approval « Offre et contrat pilote — durée 60 jours, contreparties, plafond 1 000 € ») et grille tarifaire approuvée le même jour (approval « Tarification — pilote 0 € / 60 jours, abonnement 39 € HT/mois, early adopters 29 € »).
>
> Les mentions `[À COMPLÉTER PAR LE BOARD : …]` restantes concernent l'identité de l'éditeur (raison sociale, forme juridique, siège, RCS/SIREN, signataire) et les coordonnées du restaurant pilote. La raison sociale, le SIREN et le siège ne sont pas encore constitués : ils sont suivis dans [COM-140](/COM/issues/COM-140) (backlog, board). **Aucune signature n'est valable sans ces champs.** Aucune identité d'éditeur n'a été inventée.

**Accord de pilote** pour la mise en service du service Bipcarte dans un restaurant indépendant.

## 1. Parties

**Le Prestataire** (« **Bipcarte** ») :

- Dénomination : `[À COMPLÉTER PAR LE BOARD : dénomination sociale de l'éditeur]`
- Forme juridique : `[À COMPLÉTER PAR LE BOARD : forme juridique]`
- Siège social : `[À COMPLÉTER PAR LE BOARD : siège social]`
- RCS/SIREN : `[À COMPLÉTER PAR LE BOARD : RCS/SIREN]`
- Représenté par : `[À COMPLÉTER PAR LE BOARD : nom, qualité du signataire]`

**Le Restaurant** (« **le Restaurant** ») :

- Dénomination : `[À COMPLÉTER PAR LE BOARD : dénomination du restaurant pilote]`
- Forme juridique : `[À COMPLÉTER PAR LE BOARD : forme juridique]`
- Siège / établissement : `[À COMPLÉTER PAR LE BOARD : adresse de l'établissement pilote]`
- RCS/SIREN : `[À COMPLÉTER PAR LE BOARD : RCS/SIREN]`
- Représenté par : `[À COMPLÉTER PAR LE BOARD : nom, qualité du signataire]`
- Contact opérationnel : `[À COMPLÉTER PAR LE BOARD : nom, téléphone, e-mail]`

Ci-après désignées ensemble « **les Parties** ».

## 2. Objet

Le présent accord a pour objet de définir les conditions dans lesquelles Bipcarte met le service **Bipcarte** (commande à table par QR code, sans borne et sans application) à disposition du Restaurant, à titre de pilote, dans un seul établissement, afin de tester le service en conditions réelles de service et de recueillir les retours du Restaurant.

Le service comprend, dans le périmètre MVP (20 features CŒUR, F26 incluse) : la carte digitale par table et les QR codes, le panier et l'envoi de commande, le suivi de commande, l'écran cuisine `/kitchen` et les tickets 80 mm par poste, les statuts, l'écran d'appel `/display`, la gestion des ruptures, l'éditeur de carte, l'import initial de la carte (photo/PDF, brouillon validé par le Restaurant) et la prise de commande par le personnel (`/staff`, décidée par le board — [COM-32](/COM/issues/COM-32) — et implémentée par [COM-34](/COM/issues/COM-34)).

Le service **ne comprend pas** de paiement en ligne : le règlement des commandes s'effectue au comptoir du Restaurant. Le Restaurant demeure seul vendeur des produits et seul responsable de l'encaissement, de la TVA et de l'information alimentaire (dont les allergènes).

## 3. Documents contractuels

Le présent accord est complété par :

- les Conditions générales de vente (CGV) Bipcarte (`docs/legal/cgv.md`) ;
- les Conditions générales d'utilisation (CGU) Bipcarte (`docs/legal/cgu.md`) ;
- l'Annexe de sous-traitance des données personnelles (DPA, `docs/legal/dpa-sous-traitance.md`) ;
- l'Annexe « Contreparties pilote » (`docs/legal/annexe-contreparties-pilote.md`), qui définit les contreparties attendues du Restaurant en échange du pilote gratuit, y compris le consentement pour le témoignage et la référence commerciale.

En cas de contradiction, le présent accord prévaut sur les CGV/CGU, le DPA prévaut sur les questions de protection des données personnelles, et l'Annexe « Contreparties pilote » prévaut sur les articles 8, 11 et 12 du présent accord s'agissant des contreparties du pilote, du témoignage et de la référence commerciale.

La signature du présent accord vaut acceptation sans réserve des CGV, des CGU et du DPA par le Restaurant (voir l'article 17).

## 4. Durée du pilote

4.1. Le pilote débute à la date de signature du présent accord, ou à la date d'ouverture de l'accès convenu entre les Parties, pour une durée de **60 jours (soixante jours calendaires)**.

4.2. Le pilote est **renouvelable par accord écrit des Parties** (échange d'e-mails valant accord, ou avenant). À l'issue de la période initiale, les Parties font un bilan ensemble (indicateurs, retours, suites éventuelles). Le pilote peut être prolongé ou transformé en abonnement de droit commun par avenant écrit ou par la souscription du contrat d'abonnement (`docs/legal/contrat-abonnement.md`).

4.3. Chaque Partie peut mettre fin au pilote à tout moment, sans indemnité, moyennant un préavis écrit de **7 jours calendaires**. En cas de manquement grave non réparé sous `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 15 jours]` après mise en demeure, la résiliation est acquise de plein droit.

## 5. Conditions financières

5.1. **Le pilote est gratuit : 0 € HT pendant les 60 jours** définis à l'article 4. Aucune somme n'est due par le Restaurant au titre du pilote. Le pilote ne donne lieu à aucune facture.

5.2. **Suite du pilote — abonnement.** À l'issue du pilote, si le Restaurant souhaite poursuivre le service, il souscrit le contrat d'abonnement Bipcarte (`docs/legal/contrat-abonnement.md`) aux conditions suivantes :

- **39 € HT par mois et par établissement**, TVA en sus, **sans engagement** ;
- **1er mois d'abonnement offert** aux cinq (5) restaurants pilotes sélectionnés par Bipcarte ayant signé le présent accord ;
- **tarif early adopter : 29 € HT par mois la première année** pour les 10 premiers clients payants, dans les conditions du contrat d'abonnement.

Conformément à la grille tarifaire approuvée par le board le 15 décembre 2026, le Restaurant n'est jamais engagé automatiquement à l'issue du pilote : la souscription de l'abonnement se fait par écrit (e-mail ou contrat signé).

5.3. **Facturation hors produit.** L'abonnement est facturé mensuellement, hors de l'application : facture envoyée par e-mail, réglée par virement SEPA ou via un lien de paiement externe. **Aucun encaissement de l'abonnement n'est réalisé dans l'application Bipcarte** ; le paiement en ligne des commandes des clients du Restaurant reste hors périmètre.

5.4. Les coûts suivants restent à la charge du Restaurant : accès internet, appareils (tablette, ordinateur ou téléphone), imprimante compatible 80 mm et consommables, impression et pose des QR codes, le cas échéant.

## 6. Mise en service et accès

6.1. Bipcarte ouvre au Restaurant un accès de test sur son environnement de **staging** (protégé, non indexé), puis un accès en **production** après validation par le board de Bipcarte de son environnement de production. La mise en production n'est pas un engagement de résultat ; elle est conditionnée à la validation interne de Bipcarte.

6.2. Le Restaurant participe à la mise en service : fourniture de sa carte (photo/PDF ou saisie), validation du brouillon importé avant publication, création des tables, impression et pose des QR codes, connexion des appareils `/kitchen` et `/display`.

6.3. Bipcarte forme le gérant et le personnel du Restaurant à l'utilisation du service (session de prise en main et guide remis), pendant la durée du pilote.

6.4. Le Restaurant demeure responsable de l'utilisation des accès par son personnel et de la confidentialité de ses identifiants.

## 7. Engagements de Bipcarte

Bipcarte s'engage à :

- fournir le service conformément au périmètre MVP et à sa documentation ;
- mettre en œuvre les moyens raisonnables pour assurer la disponibilité du service ; objectif **indicatif** de disponibilité pendant les heures de service du Restaurant : **99 %**, sans caractère de pénalité ni de SLA contractuel ;
- corriger les anomalies bloquantes dans les meilleurs délais et traiter en priorité les incidents affectant la prise de commande en service ;
- assurer un support par e-mail `[À COMPLÉTER PAR LE BOARD : adresse e-mail de support]` et un canal de contact direct pendant le pilote (`[À COMPLÉTER PAR LE BOARD : téléphone / messagerie]`) ;
- informer le Restaurant des évolutions et des interruptions planifiées ;
- ne pas utiliser les données et contenus du Restaurant à d'autres fins que la fourniture du service ;
- recueillir et analyser les retours du Restaurant pendant le pilote ;
- réaliser avec le Restaurant l'entretien de suivi de 20 minutes prévu à l'Annexe « Contreparties pilote ».

## 8. Engagements du Restaurant

Le Restaurant s'engage à :

- désigner un interlocuteur unique pour le pilote et participer aux points de suivi ;
- fournir des contenus exacts et à jour (carte, prix, allergènes) et valider le brouillon d'import avant publication ;
- informer les membres de son personnel concernés et assurer la bonne utilisation des écrans ;
- signaler les incidents et anomalies rencontrés ;
- respecter les CGU et ne pas modifier ni décompiler le service ;
- participer au bilan de fin de pilote (entretien et/ou questionnaire) ;
- fournir les **KPI techniques agrégés et anonymisés** prévus à la section 2 de l'Annexe « Contreparties pilote » (obligation contractuelle du pilote) ; les autres contreparties (témoignage et photo, référence commerciale, entretien de 20 minutes à J+30) sont **facultatives** et recueillies uniquement avec le consentement écrit du Restaurant dans les conditions de cette annexe ;
- ne pas communiquer d'informations confidentielles de Bipcarte à des tiers.

## 9. Indicateurs et suivi du pilote

Les Parties conviennent de suivre les indicateurs suivants, mesurés sur la base des données du service et des retours du Restaurant, **sous forme agrégée et anonymisée** (aucune donnée personnelle d'un client du Restaurant) :

- nombre de commandes passées via Bipcarte par jour et par service ;
- nombre de tables actives (QR codes scannés) ;
- temps moyen entre l'envoi d'une commande et son passage en « prête » ;
- nombre d'incidents techniques et temps de résolution ;
- retours qualitatifs du gérant et du personnel (utilité, temps gagné, difficultés).

Un point de suivi est organisé `[À COMPLÉTER PAR LE BOARD : fréquence, recommandation : toutes les 2 semaines]` pendant la durée du pilote. Les modalités de publication des KPI anonymisés figurent à l'Annexe « Contreparties pilote ».

## 10. Données personnelles et logs

10.1. Le Restaurant est responsable du traitement des données liées aux commandes de ses clients ; Bipcarte agit en qualité de sous-traitant, conformément à l'Annexe DPA jointe.

10.2. Au stade du MVP, le service ne collecte aucune donnée personnelle des clients du Restaurant (pas de compte, pas de nom, pas de téléphone, pas d'e-mail, pas de carte bancaire). L'identifiant de commande est un numéro journalier. Les logs de commandes sont conservés **30 jours**.

10.3. Bipcarte traite les données du compte gérant et les logs techniques en qualité de responsable de traitement, conformément à sa politique de confidentialité. Les données personnelles recueillies au titre des contreparties (témoignage, photo, identité du signataire de la référence commerciale) sont traitées par Bipcarte en qualité de responsable de traitement, sur la base du consentement, dans les conditions de l'Annexe « Contreparties pilote ».

10.4. **Demande de pilote et carte transmise via le formulaire.** Le Restaurant reconnaît que les coordonnées et, le cas échéant, la photo ou le PDF de sa carte, transmis lors de sa demande de pilote via le formulaire du site public, sont utilisés par Bipcarte pour traiter la demande, recontacter le Restaurant et lui envoyer le présent accord par e-mail, sur la base des mesures précontractuelles prises à sa demande et du consentement recueilli par le formulaire. La carte transmise sert exclusivement à préparer la démonstration et le brouillon de carte ; elle ne contient en principe aucune donnée personnelle. Le Restaurant s'engage à ne transmettre que sa propre carte, sans données personnelles de tiers.

10.5. À la fin du pilote, les contenus et données du Restaurant sont restitués ou supprimés dans les conditions prévues par le DPA et les CGV.

## 11. Confidentialité

Chaque Partie s'engage à préserver la confidentialité des informations non publiques de l'autre Partie obtenues dans le cadre du pilote, pendant sa durée et pendant `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 2 ans]` après son terme. Les retours d'utilisation peuvent être utilisés de manière anonymisée par Bipcarte à des fins d'amélioration du produit, sans identifier le Restaurant sans son accord écrit. Le témoignage et la référence commerciale sont régis par l'Annexe « Contreparties pilote ».

## 12. Propriété intellectuelle et communication

12.1. Le Restaurant reste propriétaire de ses contenus (nom, logo, carte, photos, textes). Bipcarte reste propriétaire du service, de son code et de sa documentation.

12.2. Bipcarte peut mentionner le Restaurant comme restaurant pilote de Bipcarte (nom, ville, éventuellement logo) et utiliser son témoignage sur son site et ses supports commerciaux **uniquement dans les conditions et selon le consentement écrit recueilli au titre de l'Annexe « Contreparties pilote »**, qui prime sur le présent article. Ce consentement peut être retiré à tout moment dans les conditions de cette annexe.

12.3. Les KPI d'utilisation ne sont publiés qu'après agrégation et anonymisation, sans donnée personnelle d'un client du Restaurant et sans identifier le Restaurant au-delà de ce qui est autorisé à l'article 12.2.

## 13. Responsabilité

13.1. Les Parties exécutent le présent accord conformément aux CGV, notamment s'agissant de la répartition des responsabilités (Restaurant responsable de la vente, des prix, des allergènes, de l'encaissement ; Bipcarte responsable de la fourniture du service).

13.2. La responsabilité de Bipcarte est plafonnée dans les conditions de l'article 8 des CGV ; pour un pilote à titre gracieux, le plafond est fixé à **1 000 € (mille euros)** tous préjudices confondus, sauf faute lourde, dol, atteinte à la vie ou à l'intégrité physique, ou manquement à la réglementation sur les données personnelles.

13.3. Le Restaurant demeure responsable des dommages causés aux clients de son établissement du fait de son activité (qualité, allergènes, prix, encaissement).

## 14. Assurance

`[À COMPLÉTER PAR LE BOARD : attestation d'assurance responsabilité civile professionnelle de Bipcarte, assureur, n° de police, montant. Ne mentionner que des couvertures réellement souscrites ; à défaut, indiquer « aucune ».]`

## 15. Force majeure

Les dispositions de l'article 12 des CGV s'appliquent.

## 16. Droit applicable et litiges

Le présent accord est régi par le droit français. Les Parties étant des professionnels, les dispositions relatives à la médiation de la consommation ne s'appliquent pas. En cas de différend, les Parties rechercheront une solution amiable pendant `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 30 jours]` ; à défaut, le litige sera porté devant le tribunal de commerce de `[À COMPLÉTER PAR LE BOARD : ville du siège social de l'éditeur]`.

## 17. Signatures

Le présent accord peut être signé par tout moyen, y compris par **e-signature simple** (acceptation de l'offre, nom du signataire, horodatage et preuve d'acceptation conservée — parcours validé par le board, [COM-111](/COM/issues/COM-111)). Le recours à la signature électronique simple est subordonné au contrôle d'un avocat sur sa valeur probante (voir `docs/legal/parcours-signature-pilote.md` § 1.5).

Fait à `[À COMPLÉTER PAR LE BOARD : lieu]`, le `[À COMPLÉTER PAR LE BOARD : date]`, en deux exemplaires originaux, chaque Partie reconnaissant avoir lu et accepté l'ensemble des dispositions, y compris l'Annexe « Contreparties pilote » et l'Annexe DPA.

**Pour Bipcarte**
Nom, qualité : `[À COMPLÉTER PAR LE BOARD : nom, qualité]`
Signature :

**Pour le Restaurant**
Nom, qualité : `[À COMPLÉTER PAR LE BOARD : nom, qualité]`
Signature :

## Annexe 1 — Description du service et périmètre MVP

Le service Bipcarte couvre les fonctionnalités suivantes, telles que décrites dans la spécification MVP du 14 décembre 2026 (20 features CŒUR, F26 incluse) :

- F01 QR unique par table ; F02 accès navigateur sans app ni compte ; F03 carte digitale ; F04 options et suppléments ; F05 note libre par plat ; F06 panier et envoi ; F07 commande en plusieurs fois (tours multiples) ; F10 paiement à la caisse (mention « à régler au comptoir ») ; F15 allergènes (14) par plat ; F16 calories et labels ; F18 suivi de statut client ; F19 alerte « commande prête » et écran `/display` ; F22 écran cuisine `/kitchen` ; F23 tickets imprimés par poste ; F27 statuts côté resto ; F28 rupture instantanée ; F30 éditeur de carte ; F31 import initial de la carte ; F32 QR codes imprimables.

F26 (prise de commande par le staff, `/staff`) est incluse dans le périmètre : décision board « F26 = OUI » (COM-32), implémentation livrée (COM-34).

Hors périmètre du MVP : paiement en ligne, SMS, multi-langue, multi-établissements, fidélité, réservation, statistiques avancées, intégration caisse.

## Annexe 2 — Autres annexes

- Annexe « Contreparties pilote » : `docs/legal/annexe-contreparties-pilote.md` (à joindre signée).
- Annexe de sous-traitance des données personnelles (DPA) : `docs/legal/dpa-sous-traitance.md` (à joindre).
- Contrat d'abonnement (suite du pilote) : `docs/legal/contrat-abonnement.md`.
