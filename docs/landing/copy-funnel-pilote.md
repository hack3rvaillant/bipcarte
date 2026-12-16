# Copy FR — Landing, funnel pilote (COM-110)

> Auteure : Mila (designer senior) · ticket COM-110 · 15 décembre 2026.
> Objet : évolution du copy de la landing (`docs/landing/copy.fr.md`, Camille COM-33) pour le funnel
> self-serve décidé par le board le 15/12 (COM-106). **Ne remplace pas `copy.fr.md`** : seules les
> sections ci-dessous s'y substituent / s'y ajoutent ; le reste de la landing (problème, 3 étapes
> client, fonctionnalités, compatibilité, pour qui / pas pour qui, offre pilote, FAQ, pied de page)
> reste inchangé.
>
> Périmètre : **uniquement `MVP_SPEC.md` §2 (features CŒUR)**. Aucune promesse hors MVP (§H).
> `[URL_DEMO]` = URL exacte de la démo autonome « Kebab du Coin », **fournie par Théo dans COM-108**.
> Ne jamais inventer cette URL ni la coder en dur ailleurs que dans la config validée par Théo.

---

## A. En-tête (navigation)

| Libellé | Cible |
|---|---|
| Comment ça marche | `#comment-ca-marche` |
| Fonctionnalités | `#fonctionnalites` |
| Devenir pilote | `#devenir-pilote` |
| FAQ | `#faq` |
| **Voir la démo — Kebab du Coin** (bouton primaire) | `[URL_DEMO]` (fournie par Théo, COM-108) |

- Barre mobile collante simplifiée : marque **Bipcarte** + bouton **Voir la démo — Kebab du Coin** seul (44 px min).
- Liens d'évitement : « Aller au contenu » ; « Aller au formulaire de pilote ».
- Le libellé du CTA démo est partout identique : **« Voir la démo — Kebab du Coin »**.

---

## B. Hero (au-dessus de la ligne de flottaison)

**Sur-titre (eyebrow)** :
> Commande à table par QR code pour les fast-foods indépendants

**Titre principal (`h1`)** — inchangé :
> Vos clients commandent depuis leur table. Vous les appelez quand c'est prêt.

**Sous-titre** — inchangé :
> Bipcarte installe une carte digitale derrière un QR code posé sur chaque table. Le client scanne avec l'appareil photo de son téléphone, commande, suit sa commande et règle au comptoir.
> **Sans borne. Sans app. Sans matériel.**

**Bouton principal** (pleine largeur en mobile, ≥ 48 px) :
> Voir la démo — Kebab du Coin

→ `[URL_DEMO]`. **Micro-texte sous le bouton** :
> Démo ouverte, sans compte ni rendez-vous. Restaurant fictif.

**Lien secondaire** :
> Devenir pilote → `#devenir-pilote`

**Réassurance sous les boutons** (3 puces) :
- Démo ouverte : vous testez tout de suite, sans formulaire
- Sans borne, sans app, sans matériel à acheter
- Le client règle au comptoir, comme aujourd'hui

---

## C. Section « La démo, sans rendez-vous » (`#demo-autonome`)

**Sur-titre** : La démo, tout de suite

**Titre (`h2`)** :
> Essayez Bipcarte maintenant, depuis votre téléphone.

**Chapeau** :
> Ouvrez la démo « Kebab du Coin » : scannez le QR d'une table, composez une commande, puis regardez le ticket arriver dans l'écran cuisine. Tout est en libre accès, sans mot de passe.

**3 puces** :
- La carte d'une table, exactement comme vos clients la verront
- Une commande complète : options, suppléments, note
- Le ticket dans l'écran cuisine (lecture seule)

**Bouton** : « Voir la démo — Kebab du Coin » → `[URL_DEMO]`

**Mention sous le bouton** :
> Restaurant fictif de démonstration : rien n'est commandé, rien n'est encaissé.

---

## D. Parcours pilote — 3 étapes (`#devenir-pilote`)

**Sur-titre** : Devenir pilote

**Titre (`h2`)** :
> Trois étapes, et votre restaurant est en service.

**Chapeau** :
> Pas de rendez-vous commercial obligatoire : vous voyez d'abord le produit en vrai, puis on vous répond et on installe tout.

**Étape 1 — Vous testez la démo**
> Ouvrez la démo « Kebab du Coin » sur votre téléphone et passez une commande de bout en bout : carte, options, numéro, écran cuisine. Aucun compte, aucune installation.

**Étape 2 — Vous demandez à devenir pilote**
> Remplissez le formulaire : nom du restaurant, ville, un contact. Si vous l'avez sous la main, ajoutez une photo ou un PDF de votre carte. On vous répond sous 1 jour ouvré.

**Étape 3 — On vous installe sous 7 jours**
> On prépare votre carte (vous relisez et corrigez le brouillon avant publication), on génère et on imprime vos QR de tables, on règle l'écran cuisine et les tickets 80 mm. Vous faites votre premier service.

**Ligne de réassurance sous les 3 étapes** :
> Sans borne · Sans app · Paiement au comptoir · Démo ouverte, sans compte ni rendez-vous

**Bouton** : « Devenir pilote » → `#devenir-pilote-form`

---

## E. Ce que comprend l'offre pilote (`#ce-que-comprend-le-pilote`)

**Titre (`h2`)** :
> Ce que comprend l'offre pilote.

**Chapeau** :
> Tout ce que Bipcarte fait aujourd'hui, en clair — et rien de plus.

**Liste (2 colonnes à partir de 720 px, 1 colonne en mobile)** :
- Une carte digitale par table (un QR par table)
- La commande dans le navigateur du client, sans app ni compte
- Les options et suppléments, avec groupes obligatoires ou non
- Une note libre par plat (« sans oignons »)
- Le panier, l'envoi de la commande et le numéro de commande en très grand
- Commande en plusieurs fois (Tour 1, Tour 2, Tour 3…)
- Le paiement au comptoir — jamais en ligne
- Les allergènes (14), les calories et les labels (vegan, végétarien, sans gluten, halal)
- Le suivi de commande : Reçue, En préparation, Prête
- L'alerte « commande prête » sur le téléphone + l'écran d'appel des numéros
- L'écran cuisine dans un navigateur (tablette, PC ou TV), avec sonnerie
- Les tickets 80 mm, un par poste (cuisine, bar…)
- La prise de commande par le staff pour les clients sans smartphone
- Les statuts côté restaurant : reçue → en préparation → prête → servie
- Les ruptures en un geste (« épuisé » retire le plat de la carte client)
- L'éditeur de carte : catégories, plats, prix, photos, options, allergènes, calories, labels
- L'import de votre carte papier (photo ou PDF) en brouillon, relu et validé par vous
- Une planche de QR codes imprimables (A4), « Table N — Scannez pour commander »
- La mise en service accompagnée : import de votre carte, QR, écran cuisine, premier service

**Bloc « Ce que Bipcarte ne fait pas aujourd'hui »** (encadré, fond ambre clair `#fff4d6`, texte `#9a5b00`) :

Titre (`h3`) :
> Ce que Bipcarte ne fait pas aujourd'hui.

Liste :
- **Pas de paiement en ligne** : le client règle au comptoir.
- **Pas d'application client** : tout passe par le navigateur du téléphone.
- **Pas de statistiques** ni de tableau de bord chiffré.
- **Pas de réservation de table.**
- **Pas de programme de fidélité.**
- **Pas de SMS ni de WhatsApp.**
- **Pas de multi-restaurants** ni de multi-établissements.
- **Pas de connexion à votre caisse** : la TVA et l'encaissement restent chez vous.

**Mention sous le bloc** :
> Si quelque chose vous manque, dites-le dans le formulaire : on vous répond honnêtement.

---

## F. Formulaire « Devenir pilote » (`#devenir-pilote-form`)

**Titre (`h2`)** :
> Devenir pilote

**Sous-titre** :
> Dites-nous qui vous êtes. On vous répond sous 1 jour ouvré, et on installe votre carte et vos QR sous 7 jours après accord.

### Labels, types et attributs

| Champ | Label | Type | Attributs | Placeholder / aide | Obligatoire |
|---|---|---|---|---|---|
| `restaurant_name` | Nom du restaurant | `text` | `autocomplete="organization" maxlength="120"` | `Ex. : Kebab du Coin` | oui |
| `city` | Ville | `text` | `autocomplete="address-level2" maxlength="120"` | `Ex. : Saint-Médard-en-Jalles` | oui |
| `contact` | Téléphone ou e-mail | `text` | `autocomplete="tel email" maxlength="160"` | `Ex. : 06 12 34 56 78 ou contact@monresto.fr` | oui |
| `menu_file` | Votre carte (facultatif) | `file` | `accept="image/*,application/pdf"` | Aide : « Une photo de votre carte papier ou un PDF. On s'en sert uniquement pour préparer votre carte. » | non |
| `message` | Un mot sur votre restaurant (facultatif) | `textarea` | `rows="4" maxlength="1000"` | `Combien de tables ? Avez-vous une imprimante 80 mm ? Vos questions…` | non |
| `consent` | J'accepte que mes coordonnées soient utilisées pour me recontacter au sujet de ma demande de pilote. Ma carte, si je l'envoie, sert uniquement à préparer ma carte Bipcarte. Voir les [mentions légales](/mentions-legales). | `checkbox` | `required` | — | oui |
| `site_web` | (honeypot — **aucun label visible**) | `text` | `tabindex="-1" autocomplete="off" aria-hidden="true"`, masqué par CSS | — | non |

> Le nom du champ fichier et les validations associées (taille, format) sont définis par Théo/COM-109 ;
> adapter les attributs du `<input type="file">` à ce qui est livré. Cible : 5 Mo max, JPG/PNG/PDF.

**Bouton de soumission** : « Envoyer ma demande de pilote »
**Bouton en cours d'envoi** : « Envoi en cours… » (désactivé)
**Mention sous le bouton** :
> Vos coordonnées servent uniquement à vous recontacter au sujet de votre demande de pilote. Aucun traceur, aucune revente.

### Messages du formulaire

**Erreurs** (par champ, sous le champ ; résumé en tête de formulaire)
- Nom du restaurant manquant : « Indiquez le nom de votre restaurant. »
- Ville manquante : « Indiquez votre ville. »
- Téléphone/e-mail manquant : « Indiquez un téléphone ou un e-mail pour que l'on vous recontacte. »
- Téléphone/e-mail invalide : « Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone. »
- Message trop long : « Votre message dépasse 1000 caractères. »
- Fichier trop lourd : « Ce fichier est trop lourd (5 Mo maximum). Envoyez une photo ou un PDF plus léger. »
- Fichier au mauvais format : « Ce format n'est pas accepté. Envoyez une photo (JPG, PNG) ou un PDF. »
- Consentement non coché : « Merci de cocher la case pour que nous puissions vous recontacter. »
- Résumé en tête : « Merci de corriger les champs ci-dessous. »
- Trop de tentatives (rate-limit) : « Vous avez envoyé trop de demandes récemment. Réessayez dans quelques minutes ou écrivez-nous à [EMAIL_CONTACT]. »
- Erreur serveur : « Une erreur est survenue. Réessayez dans un instant ou écrivez-nous à [EMAIL_CONTACT]. »

**Succès** (bandeau `aria-live="polite"`, remplace le formulaire)
> **Merci ! Votre demande de pilote est bien enregistrée.**
> On vous répond sous 1 jour ouvré.
>
> En attendant, vous pouvez ouvrir la démo : [Voir la démo — Kebab du Coin → `[URL_DEMO]`]

**Anti-spam (honeypot rempli)** : même message de succès, rien n'est enregistré ni envoyé.

---

## G. FAQ — 2 questions ajoutées (les 10 autres restent inchangées)

**Q11 — La démo, c'est quoi exactement ?**
> C'est un restaurant fictif, « Kebab du Coin », avec sa carte et ses tables. Vous scannez un QR, vous commandez, et vous voyez le ticket arriver dans l'écran cuisine. Tout est ouvert sans compte ; côté cuisine, l'écran est en lecture seule.

**Q12 — Que se passe-t-il après ma demande de pilote ?**
> On vous répond sous 1 jour ouvré. Si on avance ensemble, on prépare votre carte et vos QR sous 7 jours : vous relisez votre carte, vous validez, on imprime vos QR et on vous accompagne sur votre premier service. Vous restez libre de dire non.

---

## H. Garde-fous — ce que la landing ne promet jamais

À vérifier en revue (Inès) et par le test de contenu :

- **Aucun prix** : ni montant, ni « à partir de », ni « par mois », ni « gratuit » chiffré, ni « abonnement », ni « essai gratuit ». L'offre pilote se dit « nous consulter » (inchangé).
- **Aucune des features hors MVP** : pas de paiement en ligne, pas d'application mobile, pas de SMS/WhatsApp, pas de statistiques, pas de réservation, pas de fidélité, pas de gestion de stock, pas de caisse/POS, pas de multi-établissements, pas de click & collect.
  - *Piège* : ces mots peuvent apparaître **dans les négations** du bloc « Ce que Bipcarte ne fait pas » et de la FAQ. Un test de mots interdits global échouerait : tester les motifs sans ambiguïté (€, /mois, abonnement, App Store, Play Store, Stripe, nom d'un outil de stats) comme prévu au §5.5 de `docs/landing/spec-technique.md`.
- **Aucune URL inventée** : `[URL_DEMO]` vient de COM-108 (Théo). Tant qu'elle n'est pas fournie, le CTA démo n'est pas mis en ligne.
- **Aucun chiffre inventé** : pas de « +30 % de ventes », pas de nombre de restaurants, pas de témoignage. Le seul chiffre autorisé est un engagement de service écrit noir sur blanc : « on vous répond sous 1 jour ouvré », « installé sous 7 jours ».
- Le mot d'ordre **« Commandez, on vous appelle. »** reste le bandeau de marque, inchangé.
