# Politique de confidentialité — Bipcarte

> **BROUILLON** — document rédigé par Hélène (juriste/conformité, agent IA). Il ne constitue pas un conseil juridique et doit être relu et validé par un avocat et le board avant publication. Les mentions `[À COMPLÉTER PAR LE BOARD : …]` doivent être remplies avant mise en ligne.

Dernière mise à jour : 15 décembre 2026 (brouillon).

## 1. Qui sommes-nous ?

Bipcarte est un service de commande à table par QR code édité par `[À COMPLÉTER PAR LE BOARD : dénomination sociale, forme juridique, siège social, RCS/SIREN]`, ci-après « **Bipcarte** », « **nous** ».

Pour les traitements décrits ci-dessous, Bipcarte agit :

- en qualité de **responsable de traitement** pour le site public, les demandes de démonstration, les comptes gérants et les logs techniques de sécurité ;
- en qualité de **sous-traitant** du restaurant pour les données liées aux commandes et aux contenus du restaurant (le restaurant étant alors responsable de traitement).

Contact pour toute question relative à vos données personnelles : `[À COMPLÉTER PAR LE BOARD : adresse e-mail dédiée à la protection des données, ex. privacy@bipcarte.fr]`.

## 2. Données que nous traitons

### 2.1. Clients du restaurant (consommateurs finaux)

**Aucune donnée personnelle n'est collectée auprès des clients du restaurant au stade du MVP.**

La commande se fait sans compte, sans nom, sans téléphone, sans adresse e-mail et sans carte bancaire. Le seul identifiant est un **numéro de commande journalier** (par exemple `#042`), remis à zéro chaque nuit, qui ne contient ni ne permet de déduire une donnée personnelle. Le paiement se règle au comptoir du restaurant ; aucun paiement n'est effectué dans l'application.

Les **logs de commandes** (numéro de commande, table, contenu de la commande, statuts et horodatages) sont conservés **30 jours** dans l'application à des fins de fonctionnement du service (préparation, suivi, tickets), à l'issue desquels ils sont supprimés par le dispositif de purge RGPD (voir `README.md`, § 7).

Le restaurant peut, de sa propre initiative et sous sa responsabilité, nous transmettre des notes libres attachées à un plat (champ « note » ≤ 140 caractères). Nous recommandons au restaurant de demander à ses clients de ne pas y inscrire de données personnelles ; le cas échéant, ces notes suivent le même régime et sont conservées 30 jours.

### 2.2. Gérants de restaurant (comptes)

- Adresse e-mail de connexion ;
- mot de passe (stocké sous forme de hachage cryptographique, jamais en clair) ;
- nom du restaurant, slug, logo, paramètres de l'établissement ;
- contenus de la carte (catégories, plats, prix, options, allergènes, photos, etc.) ;
- date et heure de création du compte, logs de connexion et d'action.

### 2.3. Demande de démonstration ou de pilote (site public)

Le formulaire « Je veux une démo » du site public (`POST /demo_requests`) collecte, au présent :

- nom du restaurant ;
- ville ;
- téléphone et/ou adresse e-mail ;
- message libre ;
- case de consentement à être recontacté.

Le formulaire « Devenir pilote » qui lui succédera reprend le même modèle de demande, enrichi d'une **pièce jointe facultative** : la photo ou le PDF de la carte du restaurant (stockage du fichier à prévoir dans COM-109). Ce fichier est un contenu professionnel du restaurant (carte, plats, prix) qui ne contient en principe aucune donnée personnelle ; le restaurant s'engage à ne déposer que sa propre carte, sans données personnelles de tiers. Le fichier sert exclusivement à préparer la démonstration et le brouillon de carte (import F31).

Un champ piège anti-robot est présent dans le formulaire mais n'est jamais enregistré. Les demandes reçues déclenchent une notification par e-mail vers l'adresse de notification du service (si configurée), le cas échéant via un prestataire d'envoi d'e-mails. La carte jointe au formulaire, le cas échéant, est conservée avec le dossier de la demande (hébergement de l'application) et n'est pas jointe à cet e-mail de notification. Le prospect reçoit un accusé de réception ; lorsque sa demande est acceptée, le contrat pilote lui est adressé par e-mail à l'adresse fournie.

### 2.4. Logs techniques

Lors de l'utilisation du site et du service, des logs techniques peuvent être enregistrés par nos serveurs : adresse IP, date et heure, type de navigateur et d'appareil, pages demandées, code de réponse, en-têtes techniques nécessaires à la sécurité (rate-limiting, prévention des abus, authentification).

## 3. Finalités et bases légales

| Traitement | Finalité | Base légale (art. 6 RGPD) |
|---|---|---|
| Compte gérant | Fournir l'accès au service, authentifier le gérant, gérer la relation contractuelle | Exécution du contrat (art. 6.1.b) |
| Commandes / logs de commandes (sous-traitance) | Faire fonctionner le service de commande du restaurant (préparation, suivi, tickets) | Traitement pour le compte du restaurant, responsable de traitement ; base légale déterminée par le restaurant |
| Demandes de démonstration ou de pilote | Répondre à la demande, recontacter le prospect, présenter le service, adresser le contrat pilote | Mesures précontractuelles prises à la demande de la personne (art. 6.1.b) ou intérêt légitime à développer l'activité commerciale (art. 6.1.f) — à confirmer par un avocat ; consentement recueilli par la case du formulaire |
| Logs techniques | Sécurité du service, prévention des abus, diagnostic technique | Intérêt légitime (art. 6.1.f) |
| Prospection commerciale | Envoi d'informations sur Bipcarte à des professionnels | Intérêt légitime ou consentement selon le canal — à confirmer par un avocat |

## 4. Destinataires et sous-traitants

Nous ne vendons ni ne louons vos données personnelles. Les données sont accessibles :

- en interne, aux personnes qui en ont besoin pour fournir le service (support, technique, direction) ;
- à nos sous-traitants, pour les seuls besoins du service.

Sous-traitants et prestataires au stade du MVP :

| Prestataire | Rôle | Données concernées | Localisation |
|---|---|---|---|
| Hébergeur VPS : `[À COMPLÉTER PAR LE BOARD : nom de l'hébergeur, adresse]` | Hébergement de l'application et de la base de données | Toutes les données du service | `[À COMPLÉTER PAR LE BOARD : pays du datacenter]` |
| Prestataire d'extraction assistée par IA (import de carte F31) : `[À COMPLÉTER PAR LE BOARD : nom du prestataire, ou « aucun prestataire au lancement »]` | Extraction des plats à partir de la photo/PDF de la carte fournie par le gérant | Photo/PDF de la carte du restaurant (aucune donnée personnelle en principe ; vérifier les mentions éventuelles) | `[À COMPLÉTER PAR LE BOARD : pays]` |
| Prestataire d'envoi d'e-mails (le cas échéant) : `[À COMPLÉTER PAR LE BOARD : nom du prestataire, ou « aucun »]` | Envoi des notifications de demande de démo, des accusés de réception et des contrats pilotes | Nom du restaurant, ville, e-mail/téléphone, message (la carte jointe au formulaire n'est pas transmise par ces e-mails) | `[À COMPLÉTER PAR LE BOARD : pays]` |

## 5. Transferts de données Hors Union européenne

`[À COMPLÉTER PAR LE BOARD : indiquer si un sous-traitant est établi hors UE ou si les données sont transférées hors UE. Si oui : pays, garanties (clauses contractuelles types de la Commission européenne, décision d'adéquation) et copie des garanties disponible sur demande.]`

À défaut de sous-traitant hors UE, aucune donnée n'est transférée en dehors de l'Union européenne.

## 6. Durées de conservation

| Données | Durée |
|---|---|
| Logs de commandes (numéro, table, contenu, statuts) | **30 jours**, puis suppression |
| Notes libres par plat | **30 jours**, avec la commande |
| Compte gérant et contenus de la carte | Pendant la durée du contrat, puis `[À COMPLÉTER PAR LE BOARD : durée après résiliation, recommandation : suppression sous 30 jours après la période de récupération]` |
| Demandes de démonstration ou de pilote (dont carte photo/PDF jointe) | `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 3 ans à compter du dernier contact ; suppression de la carte après clôture du dossier]` |
| Logs techniques | `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 30 jours]` |
| Pièces comptables et factures | `[À COMPLÉTER PAR LE BOARD : durée légale applicable, ex. 10 ans, à confirmer par un avocat]` |

## 7. Sécurité

Nous mettons en œuvre des mesures techniques et organisationnelles appropriées pour protéger les données contre la perte, l'altération, la divulgation ou l'accès non autorisé : mot de passe haché, sessions protégées par cookie HttpOnly, protection CSRF, contrôle des accès aux espaces gérant et personnel, validation serveur des prix et des commandes, limitation du débit des commandes, mises à jour de sécurité régulières.

En cas de violation de données personnelles, nous appliquons les obligations des articles 33 et 34 du RGPD : notification à l'autorité de contrôle dans les 72 heures lorsque nécessaire, information des personnes concernées lorsque la violation présente un risque élevé et, lorsque nous agissons en sous-traitant, information du restaurant responsable de traitement dans les meilleurs délais.

## 8. Vos droits

Conformément à la réglementation applicable, vous disposez des droits suivants sur vos données personnelles :

- **droit d'accès** : obtenir une confirmation que vos données sont ou ne sont pas traitées et en obtenir une copie ;
- **droit de rectification** : faire corriger des données inexactes ou incomplètes ;
- **droit à l'effacement** : demander la suppression de vos données dans les cas prévus par la loi ;
- **droit à la limitation** du traitement ;
- **droit d'opposition** au traitement, notamment au traitement à des fins de prospection commerciale ;
- **droit à la portabilité** : recevoir les données que vous nous avez fournies dans un format structuré et lisible par machine ;
- **droit de ne pas faire l'objet d'une décision entièrement automatisée** produisant des effets juridiques vous concernant (à notre connaissance, aucun tel traitement n'est mis en œuvre au stade du MVP).

Pour exercer ces droits, écrivez à `[À COMPLÉTER PAR LE BOARD : adresse e-mail dédiée à la protection des données]` en précisant votre identité et la demande. Nous répondons dans un délai d'un (1) mois, prolongeable de deux (2) mois en cas de demande complexe.

Vous pouvez également introduire une réclamation auprès de la **Commission nationale de l'informatique et des libertés (CNIL)** — 3 place de Fontenoy, TSA 80715, 75334 Paris Cedex 07 — www.cnil.fr.

> **Clients du restaurant** : aucun traitement de données personnelles les concernant n'est réalisé par Bipcarte au MVP (pas de compte, pas de PII). Pour toute question sur une commande, adressez-vous au restaurant concerné.

## 9. Cookies et stockage local

Le site et le service n'utilisent **aucun cookie publicitaire ni traceur tiers**. Seuls des cookies de session strictement nécessaires au fonctionnement de l'espace gérant et du personnel sont utilisés, ainsi qu'un stockage local (localStorage/sessionStorage) pour le panier et le suivi de commande côté client. Voir la politique de cookies (`/cookies`).

## 10. Principes applicables aux clients du restaurant (résumé)

- Pas de compte, pas de nom, pas de téléphone, pas d'adresse e-mail, pas de carte bancaire.
- L'identifiant de commande est un numéro journalier, pas une donnée personnelle.
- Paiement au comptoir du restaurant.
- Logs de commandes conservés 30 jours, aucun traceur tiers, aucun profilage.

## 11. Modification de la politique

Cette politique peut être mise à jour pour refléter des évolutions légales ou techniques. La version en vigueur est publiée sur `/politique-confidentialite`, avec sa date de mise à jour.
