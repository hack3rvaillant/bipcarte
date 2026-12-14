# Copy FR — Landing Bipcarte (bipcarte.fr)

Textes prêts à intégrer, section par section. Référence structure et règles : `docs/landing/brief.md`.
Convention : `[CROCHETS]` = valeur à compléter par le board avant mise en production. Les textes entre guillemets sont à reprendre tels quels (sauf mention contraire).

---

## 0. Métadonnées SEO / Open Graph

**Balises `<head>` (production `https://bipcarte.fr/`)**

```html
<html lang="fr">
<title>Bipcarte — Commande à table par QR code, sans borne ni app</title>
<meta name="description" content="Vos clients scannent le QR de leur table, commandent depuis leur téléphone et vous les appelez quand c'est prêt. Sans borne, sans app, sans matériel. Démo gratuite.">
<link rel="canonical" href="https://bipcarte.fr/">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Bipcarte">
<meta property="og:locale" content="fr_FR">
<meta property="og:title" content="Bipcarte — Commandez, on vous appelle.">
<meta property="og:description" content="La commande à table par QR code pour les fast-foods indépendants. Sans borne, sans app, sans matériel.">
<meta property="og:url" content="https://bipcarte.fr/">
<meta property="og:image" content="https://bipcarte.fr/og-image.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Bipcarte — Commandez, on vous appelle.">
<meta name="twitter:card" content="summary_large_image">
```

> En staging : ne pas émettre `canonical`, `og:url` ni `og:image` vers `bipcarte.fr` ; conserver le `noindex` existant (meta robots `noindex, nofollow`). En prod : retirer les balises `noindex`.

**Alt de l'image Open Graph** : « Bipcarte — Commandez, on vous appelle. »
**Favicon / icônes** : réutiliser `/icon.png`, `/icon.svg` existants.

**JSON-LD facultatif (uniquement si strictement identique au visible — aucune note ni avis inventés)**

```json
{
  "@context": "https://schema.org",
  "@type": "Organization",
  "name": "Bipcarte",
  "url": "https://bipcarte.fr/",
  "description": "Commande à table par QR code pour les fast-foods indépendants, sans borne ni application."
}
```

---

## 1. En-tête (navigation)

**Marque** : `Bipcarte` (lien vers `/`, `aria-label="Bipcarte — accueil"`).
**Nom accessible du logo** : « Bipcarte ».

**Liens de navigation** (version bureau ; sur mobile, barre sticky simplifiée avec le seul CTA) :

| Libellé | Cible |
|---|---|
| Comment ça marche | `#comment-ca-marche` |
| Fonctionnalités | `#fonctionnalites` |
| Pour qui | `#pour-qui` |
| FAQ | `#faq` |
| **Je veux une démo** (bouton) | `#demo` |

**Lien d'évitement (accessibilité)** : « Aller au contenu ».
**Lien d'évitement formulaire (mobile)** : « Aller au formulaire de démo ».

---

## 2. Hero

**Sur-titre (eyebrow)** :
> Commande à table par QR code pour les fast-foods indépendants

**Titre principal (`h1`)** :
> Vos clients commandent depuis leur table. Vous les appelez quand c'est prêt.

**Sous-titre** :
> Bipcarte installe une carte digitale derrière un QR code posé sur chaque table. Le client scanne avec l'appareil photo de son téléphone, commande, suit sa commande et règle au comptoir.
> **Sans borne. Sans app. Sans matériel.**

**Bouton principal** : « Je veux une démo »
**Lien secondaire** : « Voir comment ça marche » (→ `#comment-ca-marche`)

**Réassurance sous les boutons** (3 puces courtes) :
- Sans borne, sans app, sans matériel à acheter
- Mis en service en moins d'une heure
- Pensé pour les kebab, pizza, burger, tacos, sushi et snacks indépendants

**Visuel** : mock léger d'un téléphone affichant une carte « Table 7 » et un QR code stylisé (HTML/CSS/SVG inline ou image < 40 Ko).
**Alt** : « Téléphone affichant la carte Bipcarte de la table 7 avec un plat et le bouton Commander ».

---

## 3. Problème (`#probleme`)

**Titre (`h2`)** :
> Le comptoir sature, et ce n'est pas votre cuisine le problème.

**Chapeau** :
> À midi et le soir, tout arrive en même temps : les commandes à l'oral, les questions sur la carte, les « c'est prêt ? », les clients qui regardent la file et repartent. Résultat : vous prenez du retard, et vous perdez des ventes.

**3 cartes de problème** (titre + 1–2 phrases) :

1. **La file au comptoir**
   > Prendre chaque commande à l'oral ralentit tout le monde : celui qui commande, ceux qui attendent et ceux qui veulent juste régler.

2. **Les commandes prises à l'oral se perdent**
   > « Sans oignons », « avec frites », « sauce blanche » : entre le comptoir et la cuisine, un détail se glisse toujours. Et un plat refait, c'est du temps perdu.

3. **Des clients renoncent**
   > Une carte papier illisible, une rupture qu'on découvre au comptoir, une attente qui n'en finit pas : certains préfèrent repartir.

---

## 4. Solution en 3 étapes (`#comment-ca-marche`)

**Titre (`h2`)** :
> Trois étapes, du scan à l'appel.

**Chapeau** :
> Le client fait tout depuis son téléphone. Vous, vous voyez la commande arriver en cuisine.

**Étape 1 — Scannez**
> Le client s'assoit, ouvre l'appareil photo de son téléphone et scanne le QR code de sa table. La carte du restaurant s'ouvre dans son navigateur, avec le bon numéro de table. Rien à installer, rien à créer comme compte.

**Étape 2 — Commandez**
> Il parcourt la carte, choisit ses options et ses suppléments, ajoute une note si besoin (« sans oignons »), puis envoie sa commande. Le voilà **numéro de commande** en grand, et l'avancement en direct : Reçue, En préparation, Prête.

**Étape 3 — On vous appelle**
> La commande arrive dans votre écran cuisine, avec une sonnerie, et s'imprime sur votre imprimante 80 mm si vous en avez une. Quand c'est prêt, le téléphone du client est prévenu et son numéro s'affiche en grand sur l'écran d'appel. Il récupère son plateau et règle au comptoir.

**Bandeau mot d'ordre (sous les 3 étapes)** :
> **Commandez, on vous appelle.**

**Lien texte** : « Tester avec votre carte — demander une démo » (→ `#demo`)

---

## 5. Fonctionnalités (`#fonctionnalites`)

**Titre (`h2`)** :
> Tout le parcours, du scan au comptoir.

**Chapeau** :
> Chaque brique de Bipcarte sert votre service. Pas de gadget, pas d'option « bientôt disponible » : voilà ce que vous avez dès le premier service.

### Bloc 1 — Une carte digitale par table
> Un QR code par table : le client scanne, la carte s'ouvre avec le numéro de table. Vous modifiez un plat, un prix ou une photo : la carte est à jour tout de suite, sans rien réimprimer.

### Bloc 2 — Des commandes précises
> Options et suppléments (taille, sauce, boisson…), groupes obligatoires ou non, et une note par plat jusqu'à 140 caractères. Le total se met à jour tout seul et la commande arrive en cuisine telle que le client l'a voulue.

### Bloc 3 — Allergènes, calories et labels
> Les 14 allergènes, le nombre de calories et les labels (vegan, végétarien, sans gluten, halal) s'affichent sur chaque fiche plat. Le client sait exactement ce qu'il commande.

### Bloc 4 — Un numéro, pas un compte
> Pas de nom, pas de téléphone, pas d'inscription. À la validation, le client voit son numéro de commande en très grand, comme chez McDo. Il le retrouve sur son écran de suivi et en re-scannant le QR de sa table.

### Bloc 5 — Suivi de commande et tours multiples
> Le client voit en direct : Reçue, En préparation, Prête. Il a oublié une boisson ? Il ajoute un plat depuis son suivi : c'est rattaché au même ticket (Tour 2) et apparaît en cuisine comme le reste.

### Bloc 6 — « Commande prête » : alerte et écran d'appel
> Quand le staff passe la commande en Prête, le téléphone du client affiche une bannière, sonne et vibre si son appareil l'autorise. En parallèle, son numéro s'affiche en grand sur l'écran d'appel du restaurant (TV ou tablette).

### Bloc 7 — Un écran cuisine qui sonne
> `/kitchen` s'ouvre dans le navigateur d'une tablette, d'un PC ou d'une TV : commandes du jour, la plus récente en tête, sonnerie à chaque nouvelle commande, table, tour, options, notes et allergènes mis en évidence.

### Bloc 8 — Tickets 80 mm par poste
> Chaque plat est assigné à un poste (cuisine, bar…). Chaque poste imprime son ticket sur une imprimante 80 mm depuis le navigateur : nom du resto, numéro de ticket, table, tour, lignes, options, notes et allergènes.

### Bloc 9 — Ruptures en un geste
> Un plat est épuisé ? Un interrupteur dans votre espace gérant le retire de la carte client tout de suite et bloque sa commande. Les commandes déjà passées ne bougent pas.

### Bloc 10 — Votre carte, prête en une photo
> Vous gérez votre carte vous-même : catégories, plats, prix, photos, options, allergènes, calories, labels, postes. Et si vous avez une photo ou un PDF de votre carte papier, Bipcarte la transforme en brouillon structuré : vous relisez, corrigez, puis publiez. Rien n'est publié sans votre validation.

### Bloc 11 — Vos QR codes prêts à imprimer
> Bipcarte génère une planche A4 avec les étiquettes « Table N — Scannez pour commander », le nom et le logo de votre restaurant. Vous imprimez, vous posez sur les tables, c'est prêt.

### Bloc 12 — Les clients sans smartphone aussi
> Un client n'a pas de téléphone ou n'est pas à l'aise avec le scan ? Le staff prend sa commande sur son écran, pour sa table. Elle part en cuisine exactement comme les autres, avec son numéro et son ticket papier.

---

## 6. Compatibilité et imprimante (`#compatibilite`)

**Titre (`h2`)** :
> Rien à acheter. Votre matériel actuel suffit.

**Chapeau** :
> Bipcarte fonctionne dans le navigateur. Côté client, un simple téléphone fait l'affaire ; côté restaurant, l'écran que vous avez déjà.

**Tableau ou liste de compatibilités** :

| Côté | Ce qu'il faut | Détail |
|---|---|---|
| Client | Un smartphone avec appareil photo | Safari (iPhone) ou Chrome (Android) : le scan ouvre la carte dans le navigateur. Pas d'application, pas de compte. |
| Écran cuisine | Tablette, PC ou TV avec un navigateur | `/kitchen` et `/display` s'ouvrent dans le navigateur, en plein écran si besoin. |
| Ticket | Imprimante thermique 80 mm (optionnelle) | Impression depuis le navigateur, un ticket par poste. Sans imprimante, l'écran cuisine suffit. |
| Réseau | Wi-Fi du restaurant ou 4G | La carte s'affiche en moins de 2 secondes en 4G. |

**Note importante (à afficher en petit)** :
> Le ticket Bipcarte est un bon de préparation : il n'est pas un justificatif fiscal. La TVA et l'encaissement restent gérés par votre caisse, comme aujourd'hui. Le client règle au comptoir.

---

## 7. Pour qui (`#pour-qui`)

**Titre (`h2`)** :
> Fait pour les indépendants, pas pour les chaînes.

**Chapeau** :
> Bipcarte est pensé pour un restaurant, un vrai, tenu par quelqu'un qui n'a pas de temps à perdre avec de l'informatique.

**Pour vous si…**
- Vous tenez un **kebab, une pizzeria, un burger, un tacos, un sushi ou un snack** ;
- Vous êtes **indépendant** ou une petite équipe, sans service informatique ;
- Vous voulez **désengorger le comptoir** sans embaucher ni acheter une borne ;
- Vous voulez **installer en moins d'une heure**, sans changer de caisse.

**Ce n'est pas pour vous si…**
- Vous cherchez une solution **multi-restaurants ou franchise** (pas au programme du MVP) ;
- Vous voulez **encaisser en ligne** ou remplacer votre caisse (Bipcarte ne fait ni l'un ni l'autre) ;
- Vous cherchez un **programme de fidélité** ou un outil de réservation.

**Phrase de bascule** :
> Vous êtes dans la première catégorie ? Parlons-en 15 minutes.

---

## 8. Offre pilote (`#offre-pilote`)

**Titre (`h2`)** :
> Offre pilote — nous consulter.

**Texte** :
> Bipcarte démarre avec un petit nombre de restaurants pilotes, accompagnés personnellement. Pas de tarif public pour le moment : on regarde ensemble ce qu'il vous faut, et on vous dit clairement ce que comprend l'offre pilote.

**Ce qui est compris dans l'offre pilote** :
- La mise en service de votre carte (import photo/PDF de votre carte papier, relecture et correction avec vous)
- La génération et l'impression de vos QR codes de tables
- La configuration de l'écran cuisine et des tickets 80 mm
- Un accompagnement sur votre premier service réel
- Une mise en service en moins d'une heure

**Bouton** : « Je veux une démo » (→ `#demo`)

> _Note d'intégration (non affichée) : ne jamais afficher de prix, de fourchette, de « gratuit » ou d'abonnement tant que le board n'a pas validé la tarification._

---

## 9. FAQ (`#faq`)

**Titre (`h2`)** :
> Questions fréquentes.

**Format** : liste de questions/réponses (accordéon ou liste simple, sans JS obligatoire ; `<details>/<summary>` convient).

**Q1 — Il faut acheter du matériel ?**
> Non. Le client utilise son téléphone, et le restaurant utilise l'écran qu'il a déjà (tablette, PC ou TV avec un navigateur). Une imprimante 80 mm est utile pour les tickets, mais elle est optionnelle : tout s'affiche aussi dans l'écran cuisine.

**Q2 — Mes clients doivent-ils installer une application ?**
> Non. Ils scannent le QR avec l'appareil photo de leur téléphone : la carte s'ouvre directement dans leur navigateur. Aucun téléchargement, aucun compte à créer.

**Q3 — Et un client qui n'a pas de smartphone ?**
> Le staff peut prendre sa commande sur son écran, pour sa table. Elle suit exactement le même parcours : même numéro, même écran cuisine, même ticket papier.

**Q4 — Est-ce que ça remplace ma caisse ?**
> Non. Bipcarte gère la commande à table et l'envoi en cuisine. Le paiement se fait au comptoir, comme aujourd'hui. Le ticket Bipcarte est un bon de préparation et non un justificatif fiscal : la TVA et l'encaissement restent dans votre caisse.

**Q5 — Combien ça coûte ?**
> Bipcarte est en phase pilote avec un petit nombre de restaurants. Il n'y a pas encore de tarif public : demandez une démo, on vous explique ce que comprend l'offre pilote et on répond à vos questions.

**Q6 — Combien de temps pour installer le service ?**
> Moins d'une heure pour être prêt : la carte, les QR des tables, l'écran cuisine et les réglages des tickets. Vous envoyez votre carte papier en photo ou en PDF, Bipcarte prépare un brouillon, vous relisez, corrigez et publiez.

**Q7 — Puis-je gérer mes plats épuisés et ma carte moi-même ?**
> Oui. Dans votre espace gérant, vous modifiez votre carte (plats, prix, photos, options, allergènes, calories, labels) et vous retirez un plat d'un simple interrupteur « épuisé » : il disparaît de la carte client tout de suite et n'est plus commandable.

**Q8 — Mes données et celles de mes clients sont-elles protégées ?**
> Le client qui commande ne laisse aucune donnée personnelle : pas de nom, pas de téléphone, pas d'e-mail, pas de carte bancaire. Seul un numéro de commande est généré, remis à zéro chaque nuit. La page n'utilise aucun traceur publicitaire ni outil de statistiques externe. Les coordonnées que vous laissez dans le formulaire de démo servent uniquement à vous recontacter — voir les [mentions légales](/mentions-legales).

**Q9 — Est-ce que ça marche sur un petit téléphone et en 4G ?**
> Oui. La carte est conçue d'abord pour mobile (écran de 360 px) et se charge en moins de 2 secondes en 4G. Elle s'ouvre dans Safari sur iPhone et Chrome sur Android.

**Q10 — Vous faites du paiement en ligne, du SMS ou une application ?**
> Pas aujourd'hui. Bipcarte couvre la commande à table par QR, le suivi, l'alerte « prête » et l'écran cuisine. Le paiement se fait au comptoir. Si ces sujets évoluent, les restaurants pilotes seront prévenus en premier.

---

## 10. CTA final + formulaire de démo (`#demo`)

**Titre (`h2`)** :
> Je veux une démo

**Sous-titre** :
> Laissez-nous vos coordonnées : on vous rappelle sous 1 jour ouvré pour une démo de 15 minutes, avec une carte de votre restaurant si vous le souhaitez.

**Réassurance (petites puces)** :
- Démo gratuite et sans engagement
- 15 minutes au téléphone ou en visio
- Aucun matériel à prévoir

### Labels et placeholders du formulaire (exacts)

| Champ | Label | Type | Attribut | Placeholder / aide | Obligatoire |
|---|---|---|---|---|---|
| `restaurant_name` | Nom du restaurant | `text` | `autocomplete="organization" maxlength="120"` | `Ex. : Kebab du Coin` | oui |
| `city` | Ville | `text` | `autocomplete="address-level2" maxlength="120"` | `Ex. : Saint-Médard-en-Jalles` | oui |
| `contact` | Téléphone ou e-mail | `text` | `autocomplete="tel email" maxlength="160"` | `Ex. : 06 12 34 56 78 ou contact@monresto.fr` | oui |
| `message` | Votre message (facultatif) | `textarea` | `maxlength="1000" rows="4"` | `Combien de tables ? Avez-vous une imprimante 80 mm ? Vos questions…` | non |
| `consent` | J'accepte que mes coordonnées soient utilisées pour me recontacter au sujet de ma demande de démo. Voir les [mentions légales](/mentions-legales). | `checkbox` | `required` | — | oui |
| `site_web` | (honeypot — **aucun label visible**) | `text` | `tabindex="-1" autocomplete="off" aria-hidden="true"`, masqué par CSS | — | non |

**Bouton de soumission** : « Envoyer ma demande de démo »
**Bouton en cours d'envoi** : « Envoi en cours… » (désactivé)
**Mention sous le bouton** : « Vos coordonnées servent uniquement à vous recontacter au sujet de votre demande de démo. Aucun traceur, aucune revente. »

### Messages du formulaire

**Erreurs (par champ, sous le champ ; + résumé en tête de formulaire)**
- Nom du restaurant manquant : « Indiquez le nom de votre restaurant. »
- Ville manquante : « Indiquez votre ville. »
- Téléphone/e-mail manquant : « Indiquez un téléphone ou un e-mail pour que l'on vous recontacte. »
- Téléphone/e-mail invalide : « Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone. »
- Message trop long : « Votre message dépasse 1000 caractères. »
- Consentement non coché : « Merci de cocher la case pour que nous puissions vous recontacter. »
- Formulaire invalide (résumé en tête) : « Merci de corriger les champs ci-dessous. »
- Trop de tentatives (rate-limit) : « Vous avez envoyé trop de demandes récemment. Réessayez dans quelques minutes ou écrivez-nous à [EMAIL_CONTACT]. »
- Erreur serveur : « Une erreur est survenue. Réessayez dans un instant ou écrivez-nous à [EMAIL_CONTACT]. »

**Succès (bandeau `aria-live="polite"`, remplace le formulaire ou s'affiche au-dessus)**
> **Merci ! Votre demande est bien enregistrée.**
> Nous vous recontactons sous 1 jour ouvré au numéro ou à l'adresse indiqués. À très vite !

**Anti-spam (honeypot rempli)** : afficher le même message de succès, ne rien enregistrer ni envoyer.

---

## 11. Pied de page

**Colonne marque** :
> **Bipcarte**
> Commandez, on vous appelle.
> La commande à table par QR code pour les fast-foods indépendants.

**Liens** :
- Mentions légales → `/mentions-legales`
- CGU → `/cgu`
- Contact → `mailto:[EMAIL_CONTACT]`

**Mention bas de page** :
> © 2026 Bipcarte — Tous droits réservés.

**Libellés accessibles** :
- Lien mentions légales : « Mentions légales »
- Lien CGU : « Conditions générales d'utilisation »
- Logo pied de page : « Bipcarte »

---

## 12. Mentions légales et CGU (gabarits à trous)

> Les valeurs entre `[CROCHETS]` sont à fournir par le board avant la mise en production. **Ne rien inventer** : numéro SIREN, adresse, hébergeur, durée de conservation. En attendant, les pages peuvent afficher le gabarit avec les trous visibles sur staging uniquement. La production publique `bipcarte.fr` ne doit pas être ouverte avec des trous.

### 12.1 Page `/mentions-legales`

**Titre (`h1`)** : Mentions légales

**1. Éditeur du site**
> Le site bipcarte.fr est édité par [RAISON_SOCIALE], [FORME_JURIDIQUE] au capital de [CAPITAL], immatriculée au Registre du commerce et des sociétés de [VILLE_RCS] sous le numéro [SIREN_RCS], dont le siège social est situé [SIEGE_SOCIAL].
> Numéro de TVA intracommunautaire : [NUMERO_TVA] (le cas échéant).
> Contact : [EMAIL_CONTACT] — [TELEPHONE_CONTACT].

**2. Directeur de la publication**
> [DIRECTEUR_PUBLICATION], en qualité de [FONCTION].

**3. Hébergement**
> Le site est hébergé par [HEBERGEUR_NOM], [HEBERGEUR_ADRESSE], [HEBERGEUR_TELEPHONE].

**4. Propriété intellectuelle**
> L'ensemble des éléments du site bipcarte.fr (textes, logos, graphismes, photographies, interfaces, bases de données) est la propriété exclusive de [RAISON_SOCIALE] ou de ses partenaires. Toute reproduction, représentation, modification ou exploitation, totale ou partielle, sans autorisation écrite préalable est interdite.

**5. Données personnelles (RGPD)**
> Responsable du traitement : [RAISON_SOCIALE], [SIEGE_SOCIAL] — contact : [EMAIL_CONTACT].
>
> **Demandes de démo.** Les données saisies dans le formulaire « Je veux une démo » (nom du restaurant, ville, téléphone ou e-mail, message, date de la demande) sont utilisées uniquement pour recontacter le demandeur au sujet de sa demande de démo. Base légale : votre consentement. Ces données sont conservées [DUREE_CONSERVATION_DEMANDES] puis supprimées.
>
> **Commandes clients.** Le service de commande à table ne collecte aucune donnée personnelle du client (pas de nom, pas de téléphone, pas d'e-mail, pas de paiement). Seul un numéro de commande journalier est généré. Les journaux techniques sont conservés 30 jours au maximum.
>
> **Vos droits.** Vous disposez d'un droit d'accès, de rectification, d'effacement, de limitation, d'opposition et de portabilité de vos données. Pour l'exercer, écrivez à [EMAIL_CONTACT]. Vous pouvez également introduire une réclamation auprès de la CNIL (www.cnil.fr).
>
> **Hébergement des données.** Les données sont hébergées dans l'Union européenne, chez [HEBERGEUR_NOM].

**6. Cookies et traceurs**
> Le site bipcarte.fr n'utilise aucun cookie publicitaire, aucun outil de mesure d'audience externe et aucun traceur tiers. Seul un cookie technique de session, nécessaire au fonctionnement du formulaire (protection contre les requêtes frauduleuses), peut être déposé.

**7. Liens externes / responsabilité**
> Le site peut contenir des liens vers des sites tiers dont [RAISON_SOCIALE] n'est pas responsable du contenu. [RAISON_SOCIALE] s'efforce d'assurer l'exactitude des informations publiées, sans pouvoir garantir l'absence d'erreur ou d'interruption du service.

**8. Droit applicable**
> Les présentes mentions légales sont soumises au droit français. En cas de litige, les tribunaux de [VILLE_TRIBUNAUX] sont compétents.

### 12.2 Page `/cgu`

**Titre (`h1`)** : Conditions générales d'utilisation

**1. Objet**
> Les présentes conditions générales d'utilisation (CGU) encadrent l'utilisation du site public bipcarte.fr et du service Bipcarte, édité par [RAISON_SOCIALE]. En accédant au site, l'utilisateur accepte les présentes CGU.

**2. Accès au site**
> Le site public est accessible gratuitement et sans compte. L'accès au service Bipcarte pour un restaurant est soumis à la conclusion d'un contrat ou d'une convention pilote avec [RAISON_SOCIALE].

**3. Description du service**
> Bipcarte met à disposition d'un restaurant une carte digitale accessible par QR code, la prise de commande à table par le client ou par le staff, le suivi de commande, l'écran cuisine et l'impression de bons de préparation. Le service n'inclut pas le paiement en ligne : le règlement des commandes s'effectue directement auprès du restaurant. Les bons de préparation émis par Bipcarte ne constituent pas des justificatifs fiscaux ; la facturation et la TVA relèvent de la caisse du restaurant.

**4. Obligations de l'utilisateur**
> L'utilisateur s'engage à utiliser le site conformément à la loi et à ne pas porter atteinte à son fonctionnement, notamment en tentant d'accéder sans autorisation aux espaces protégés (admin, cuisine, staff) ou en envoyant des demandes frauduleuses ou en masse via le formulaire.

**5. Propriété intellectuelle**
> La marque Bipcarte, les textes, interfaces, logos et éléments graphiques sont la propriété exclusive de [RAISON_SOCIALE]. Toute reproduction sans autorisation est interdite.

**6. Données personnelles**
> Le traitement des données personnelles est décrit dans les [mentions légales](/mentions-legales).

**7. Responsabilité**
> [RAISON_SOCIALE] fournit le site et le service avec diligence, sans garantie d'absence d'interruption ou d'erreur. La disponibilité du service peut être limitée par des opérations de maintenance, des pannes réseau ou des cas de force majeure. Les mentions et informations des cartes (prix, allergènes, calories, labels) sont renseignées sous la responsabilité du restaurant.

**8. Modification des CGU**
> [RAISON_SOCIALE] peut modifier les présentes CGU à tout moment. Les CGU applicables sont celles en vigueur à la date d'accès au site.

**9. Droit applicable et litiges**
> Les présentes CGU sont soumises au droit français. En cas de litige, une solution amiable sera recherchée avant toute action judiciaire devant les tribunaux compétents de [VILLE_TRIBUNAUX].

---

## 13. Textes réservés (à ne pas intégrer en production)

- `offre pilote — nous consulter` est la seule formulation commerciale autorisée. Aucune grille tarifaire.
- Pas de témoignages, pas de logos clients, pas de notes chiffrées (« +30 % de ventes ») tant qu'ils ne reposent pas sur des mesures réelles validées par le board.
- Pas de mention de SMS, paiement en ligne, application mobile, multi-langue, multi-restaurants, fidélité, réservation, gestion de stock, caisse.
- Pas d'URL de staging, pas d'identifiants ou de mention d'accès Basic dans un contenu public.
