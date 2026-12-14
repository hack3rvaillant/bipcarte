# Documents juridiques — Bipcarte

> **Statut global : BROUILLONS.** Tous les documents de ce dossier ont été rédigés par Hélène (juriste/conformité, agent IA) sur la base de `MVP_SPEC.md` et `decisions.json`, complétés par la décision board COM-32 « F26 = OUI » (périmètre MVP : 20 features CŒUR, F26 prise de commande par le staff incluse ; implémentée par COM-34). Ils ne constituent pas un conseil juridique. **Aucun document ne doit être publié ni signé sans relecture et validation par un avocat et le board.**

Dernière mise à jour : 14 décembre 2026.

## 1. Sommaire et statut

| Fichier | Objet | Statut | Page en ligne |
|---|---|---|---|
| `cgv.md` | Conditions générales de vente B2B (Bipcarte → restaurant) | Brouillon — à valider avocat/board | `/cgv` |
| `cgu.md` | Conditions générales d'utilisation du site et du service | Brouillon — à valider avocat/board | `/cgu` |
| `mentions-legales.md` | Mentions légales (LCEN art. 6-III) | Brouillon — identité éditeur/hébergeur à compléter | `/mentions-legales` |
| `politique-confidentialite.md` | Politique de confidentialité RGPD | Brouillon — à valider avocat/board | `/politique-confidentialite` |
| `politique-cookies.md` | Cookies et stockages locaux | Brouillon — à valider avocat/board | `/cookies` |
| `dpa-sous-traitance.md` | Annexe RGPD art. 28 (sous-traitance Bipcarte ↔ restaurant) | Brouillon — à joindre aux CGV et au contrat pilote | — (annexe contractuelle) |
| `contrat-pilote.md` | Accord de pilote pour le premier restaurant | Brouillon — conditions financières/parties à compléter | — (signature) |
| `README.md` | Ce sommaire | — | — |

### CGU et CGV : deux documents séparés

Les CGU et les CGV ont été rédigées comme **deux documents distincts**, car ils répondent à deux logiques différentes :

- les **CGV** encadrent la relation commerciale B2B Bipcarte ↔ restaurant (prix, durée, résiliation, responsabilité, confidentialité) ;
- les **CGU** encadrent l'usage du site et du service par tous les utilisateurs (visiteurs, gérant, personnel, clients du restaurant) et rappellent que la vente des repas ne lie que le restaurant et son client.

Les deux textes se renvoient l'un à l'autre et prévoient une règle de priorité (les CGV prévalent sur les CGU pour la relation Bipcarte–restaurant, et le contrat pilote prévaut sur les CGV en cas de contradiction). Une fusion en un seul document « CGU/CGV » est possible si l'avocat le recommande, notamment si la commercialisation se fait uniquement par signature d'un contrat unique ; le board tranchera.

## 2. Champs `[À COMPLÉTER PAR LE BOARD]` à fournir

**Règle absolue : aucune identité d'éditeur n'a été inventée** (pas de SIREN, RCS, capital, siège, assurance, forme juridique, hébergeur, prestataire). Tous ces champs sont des crochets à remplir avec des informations exactes et vérifiables.

### 2.1. Identité de l'éditeur Bipcarte (bloquant pour toute publication)

- Dénomination sociale
- Forme juridique
- Capital social
- Siège social (adresse complète)
- RCS / SIREN (et ville du greffe)
- Numéro de TVA intracommunautaire (ou mention « non assujetti »)
- Adresse e-mail de contact générale
- Numéro de téléphone
- Directeur de publication (nom et qualité)
- Adresse e-mail dédiée à la protection des données (ex. privacy@bipcarte.fr)
- Adresse e-mail de support
- Statut du dépôt de marque INPI « Bipcarte » (n° de dépôt, date) — ticket COM-30
- Ville du siège pour la clause de juridiction (tribunal de commerce compétent)

### 2.2. Hébergement et sous-traitants

- Nom, adresse, téléphone, site web de l'hébergeur (VPS)
- Pays du datacenter et garanties de transfert éventuelles
- Prestataire d'extraction assistée par IA pour l'import de carte F31 (nom, pays, garanties) ou mention « aucun »
- Prestataire d'envoi d'e-mails pour les demandes de démo (nom, pays) ou mention « aucun »

### 2.3. Conditions commerciales et contractuelles

- Conditions financières de l'offre pilote (gratuité ou tarif, durée, facturation, TVA)
- Durée initiale de l'abonnement et modalités de renouvellement
- Durée de préavis de révision tarifaire ; taux des pénalités de retard ; durée avant suspension pour impayé
- Montant forfaitaire du plafond de responsabilité (CGV et contrat pilote)
- Durée de remise des contenus après résiliation
- Durées de conservation : logs techniques, leads du formulaire de démo, données après résiliation, pièces comptables
- Polices d'assurance responsabilité civile professionnelle réellement souscrites (assureur, n° de police, montant) — ou mention « aucune » assumée
- Durées de préavis : non-réparation d'un manquement, opposition à un sous-traitant ultérieur, confidentialité post-contractuelle, recherche amiable
- Taux indicatif de disponibilité pendant le pilote, fréquence des points de suivi
- Parties au contrat pilote : identité complète du restaurant pilote et de son représentant
- Accord (oui/non) pour être cité comme restaurant pilote

### 2.4. Valeurs proposées reprises dans les pages HTML en ligne (à confirmer explicitement par le board avant mise en production)

Les pages publiques (`/cgv`, `/cgu`, `/politique-confidentialite`) affichent aujourd'hui ces valeurs par défaut proposées dans les `.md` (`[À COMPLÉTER PAR LE BOARD : … recommandation : X]`) ; elles ne sont pas validées et doivent être confirmées ou corrigées par le board avant publication :

- préavis de révision tarifaire : 30 jours (CGV art. 3) ;
- pénalités de retard : taux légal + 10 points ; suspension après mise en demeure restée sans effet 8 jours (CGV art. 3) ;
- durée initiale de l'abonnement : 12 mois, renouvellement tacite (CGV art. 4) ;
- délai de réparation d'un manquement grave : 15 jours (CGV art. 4) ;
- préavis de fin de pilote : 7 jours (CGV art. 4) ;
- période de récupération des contenus après résiliation : 30 jours (CGV art. 4) ;
- durée de confidentialité post-contractuelle : 2 ans (CGV art. 11) ;
- résiliation pour force majeure prolongée : 30 jours (CGV art. 12) ;
- délai de recherche amiable : 30 jours (CGV art. 14) ;
- faculté de résiliation après modification des CGV : 30 jours (CGV art. 14) ;
- préavis avant fermeture définitive de l'accès gérant : 15 jours (CGU art. 8) ;
- conservation des demandes de démonstration : 3 ans à compter du dernier contact (politique de confidentialité).

## 3. Points sensibles à faire relire par un avocat

1. **Droit de rétractation des professionnels** (CGV art. 14.3) : l'article L. 221-3 du Code de la consommation peut étendre le droit de rétractation de 14 jours à certains professionnels (moins de 6 salariés, contrat hors activité principale). À confirmer et, le cas échéant, adapter la clause.
2. **Médiation de la consommation** : position retenue = non applicable aux relations B2B (art. L. 611-1 C. conso). À confirmer, notamment si le site public s'adresse aussi à des consommateurs.
3. **Vente des repas et responsabilité de l'information alimentaire** (allergènes, règlement UE 1169/2011) : le restaurant est responsable de traitement/exploitant ; Bipcarte est un outil. À confirmer, y compris pour la prise de commande par le staff (F26).
4. **Clause de responsabilité et plafond** (CGV art. 8) : vérifier l'opposabilité du plafond, la liste des exclusions (faute lourde, dol, données personnelles) et la cohérence CGV / contrat pilote.
5. **Qualification RGPD** : Bipcarte responsable de traitement pour le site, les leads et les comptes gérants ; sous-traitant pour les commandes du restaurant. À confirmer, notamment pour les **logs techniques** (qui contiennent des IP) et les **notes libres** (F05) qui pourraient contenir des données personnelles saisies par le client.
6. **DPA** : pertinence de conclure un DPA alors qu'aucune donnée personnelle client n'est collectée au MVP (approche par précaution retenue). Vérifier la durée de notification des violations (48 h proposées), l'audit, la liste des sous-traitants ultérieurs et les transferts.
7. **Import de carte par IA (F31)** : envoi de la photo/PDF de la carte à un prestataire de vision — vérifier le cadre contractuel (DPA du prestataire), la localisation et l'absence de données personnelles dans les images.
8. **Cookies** : position « cookies strictement nécessaires, pas de bandeau » — à confirmer au regard des lignes directrices CNIL, notamment si un outil de mesure d'audience est ajouté plus tard. Documenter précisément le nom du cookie de session et sa durée.
9. **CGV B2B — communication préalable** (art. L. 441-1 et suivants du Code de commerce) : vérifier la formulation et les mentions obligatoires applicables (notamment facturation, délais de paiement, pénalités, indemnité forfaitaire de 40 €).
10. **Force majeure, confidentialité, données après résiliation** : vérifier les durées et l'articulation avec le DPA.
11. **Marque « Bipcarte »** : la publication des mentions légales et de la politique de confidentialité ne doit intervenir qu'après vérification INPI et achat des domaines (ticket COM-30) et validation board du staging (COM-31).
12. **Politique de confidentialité — bases légales** : intérêt légitime vs consentement pour les leads et la prospection ; durées de conservation (3 ans proposés pour les leads).
13. **Mentions légales — hébergeur** : s'assurer que l'hébergeur VPS est bien qualifié d'hébergeur au sens de la LCEN et que ses coordonnées exactes sont publiées.
14. **Contrat pilote** : vérifier la cohérence des conditions financières, de la durée et des indicateurs avec le board ; faire signer par une personne habilitée.

## 4. Périmètre produit pris en compte (vérifié dans `MVP_SPEC.md` et `decisions.json`)

- B2B : restaurants indépendants (fast-foods, kebabs, pizzas, burgers, snacks).
- MVP = **20 features CŒUR** : les 19 features listées dans `decisions.json` (`core_mvp`) plus F26 (prise de commande par le staff), décidée « F26 = OUI » par le board (COM-32) et implémentée dans l'application (COM-34, routes `/staff`). `decisions.json` et `MVP_SPEC.md` du dépôt n'ont pas encore été mis à jour pour refléter cette décision ; les textes juridiques présentent `/staff` comme disponible.
- Clients finaux : pas de compte, pas de nom, pas de téléphone, pas d'e-mail, pas de carte bancaire ; identifiant = numéro de commande journalier.
- Logs de commandes conservés **30 jours** ; aucun tracker tiers.
- Paiement au comptoir du restaurant (aucun paiement dans l'application).
- Hors MVP (jamais présenté comme existant dans les textes) : paiement en ligne, SMS, multi-langue, multi-établissements, fidélité, réservation, statistiques avancées, intégration caisse.
- Langue : français uniquement.

## 5. Pages publiques du site

Les pages publiques correspondantes sont servies par l'application Rails :

- `/mentions-legales` — mentions légales
- `/cgv` — conditions générales de vente
- `/cgu` — conditions générales d'utilisation
- `/politique-confidentialite` — politique de confidentialité
- `/cookies` — politique de cookies

Les pages affichent proprement « information à venir » pour les champs d'identité non encore fournis par le board (aucun crochet `[À COMPLÉTER]` visible). Les liens sont présents dans le pied de page.

Les pages sont rédigées de façon exacte sur l'état réel du produit : la marque n'est pas présentée comme déposée (seule une vérification d'antériorité est en cours, le dépôt INPI étant annoncé avant l'ouverture du service — COM-30), l'assurance est formulée au conditionnel (« le cas échéant »), l'espace `/staff` est présenté comme disponible (F26 décidée par COM-32, implémentée par COM-34) et le formulaire de demande de démonstration est décrit au présent (COM-43, `POST /demo_requests`).

## 6. Conservation 30 jours des logs de commandes — traçabilité

Les textes (politique de confidentialité, CGV, CGU, contrat pilote) annoncent une conservation des logs de commandes de **30 jours** puis leur suppression. La purge automatique correspondante fait l'objet du ticket **COM-41** (PR en cours d'intégration, job `PurgeExpiredOrdersJob`) et n'est pas encore fusionnée dans `main` à la date de ce brouillon. Tant que cette purge n'est pas en production, la suppression effective doit être assurée manuellement ; la mise en production est conditionnée à la validation board du staging (**COM-31**) et au dépôt INPI (**COM-30**).

## 7. Prochaines étapes

1. Le board complète les champs de la section 2 (identité, hébergeur, conditions commerciales).
2. Un avocat relit les points de la section 3 et valide les textes.
3. Les pages Rails sont mises à jour avec les informations validées et la date de mise à jour.
4. Fusionner COM-41 (purge RGPD 30 jours) avant toute mise en production.
5. Publication en production uniquement après validation board du staging (COM-31) et du dépôt INPI (COM-30).
