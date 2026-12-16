# Kit d'approche commerciale — Bipcarte

Pour les restaurants indépendants de Saint-Médard-en-Jalles (kebabs, burgers, tacos, pizzas, sushi, snacks, rôtisseries, food-trucks sédentaires).
Vérifié contre `MVP_SPEC.md` et `decisions.json` (20 features CŒUR, F26 acceptée le 14/12/2026 ; F21/F29 rejetées ; le reste hors MVP) : **ne rien promettre qui n'est pas dans la liste ci-dessous.**

> **Lien de démo** : tant que COM-108 n'est pas livré, l'URL exacte de la démo autonome « Kebab du Coin » n'existe pas. Dans tous les messages ci-dessous, le lien est noté `[LIEN_DEMO]` et doit être remplacé par l'URL exacte fournie par Théo (COM-108), **vérifiée avant le premier envoi**. **`staging.bipcarte.fr` est un environnement de test interne : ne jamais communiquer ce lien à un prospect** (email, WhatsApp, DM, signature ou appel). La démo se montre en direct (écran partagé / RDV) ou via une démo publique dédiée, uniquement quand le board l'aura validée.

## Ce que Bipcarte fait (MVP) — à dire

- Le client **scanne un QR code sur sa table** : la carte s'ouvre dans son navigateur, **sans app à installer ni compte à créer**.
- Il choisit ses plats, options, notes et envoie sa commande : il obtient un **numéro de commande en grand** et suit l'avancement (Reçue / En préparation / Prête) en temps réel.
- La cuisine reçoit les commandes sur un **écran KDS** dans un navigateur (`/kitchen`), avec sonnerie sur nouvelle commande, et le comptoir un écran de suivi.
- **Alerte « commande prête »** chez le client (bannière + son + vibration) et écran d'appel (`/display`) sur TV ou tablette.
- **Prise de commande par le personnel** (F26, `/staff`) pour le client sans smartphone ou qui ne veut pas scanner : le staff choisit la table et envoie la commande dans le même parcours (KDS, tickets, suivi).
- **Paiement au comptoir** : aucun paiement en ligne dans l'app, aucun compte Stripe à ouvrir.
- **Éditeur de carte** simple + **import de la carte papier/PDF** (brouillon relu et validé par le gérant avant publication), **rupture instantanée** (bouton « épuisé »), **QR codes imprimables** (planche A4 par resto, URL stable).
- Allergènes (14 INCO), kcal et labels (vegan, végétarien, sans gluten, halal) par plat.

## Ce que Bipcarte ne fait pas encore — à ne PAS promettre

- Pas de **paiement en ligne** (F09) ni de prépaiement / pourboire / split.
- Pas d'**app client**, pas de **fidélité**, pas de **statistiques**, pas de **réservation** (F41, F37, F39, F36).
- Pas de **WhatsApp / SMS** automatique ni de **traduction** de la carte (F40, F14).
- Pas de **ticket fiscal** : le ticket 80 mm est un **bon de préparation**, la TVA reste à la caisse existante (F17 hors MVP).
- Pas de **marketplace / site click & collect** (F35), pas de **livraison**, ni de connexion Uber Eats/Deliveroo (F42).

## Script d'appel — 30 secondes

> « Bonjour, je m'appelle Léon, je travaille pour **Bipcarte**, une solution de commande à table par QR code pour les restos indépendants de Saint-Médard. Concrètement, vos clients scannent le QR sur la table, commandent depuis leur téléphone **sans installer d'app**, et votre cuisine voit la commande sur un écran avec la sonnerie. Vous n'avez **aucune borne à acheter** et le client **paie toujours au comptoir** comme aujourd'hui.
> Est-ce que vous perdez du temps en ce moment à prendre les commandes au comptoir ou au téléphone sur le service du midi ? »

Variante matinale / rush (appeler entre 14h30 et 16h30 ou après 21h30) :

> « Bonjour, je ne vous dérange pas en plein service ? Une question rapide : quand vous avez une file au comptoir, vous prenez les commandes sur quel support aujourd'hui ? »

Enchaînement si intéressé :

> « Je peux vous montrer en 3 minutes la démo en ligne sur un menu de kebab type. Vous êtes plutôt dispo demain matin ou jeudi après 14h30 ? »

Questions de qualification à poser pendant l'appel (voir plus bas) :
1. Combien de couverts/commandes par jour au rush ?
2. Vous avez une salle où les clients s'asseyent, ou surtout du à emporter ?
3. Vous utilisez déjà un QR code de commande, une borne, ou une appli de caisse ?
4. Vous êtes sur Uber Eats / Deliveroo aujourd'hui ?

## Kit outbound écrit 1-à-1 (protocole Hostinger + approbation Paperclip)

**Cadre d'envoi — AUCUN envoi direct.** Tout email de prospection (premier contact ou relance) suit le
`prospection/PROTOCOLE_ENVOI_EMAILS.md` et le **verrou global d'envoi COM-145** (`prospection/outbound-gel.json`
gelé + `prospection/autorisation-envoi.json` requis, refus par défaut) :
- chaque message est créé en **brouillon** dans la boîte `demo@bipcarte.fr` via l'API Hostinger Mail
  (`prospection/scripts/gestion_brouillons_mail_hostinger.py creer`) ;
- le **contenu exact** (destinataire, objet, corps, source de l'adresse) est soumis à une **carte d'approbation
  Paperclip** (`request_confirmation`, `human_only`) ; l'envoi n'a lieu qu'après acceptation humaine de **ce
  brouillon précis** ;
- aucun outil d'envoi direct ou d'emailing de masse n'est autorisé (ni Brevo ni un autre) ; toute utilisation
  d'un autre outil exigerait une décision écrite du board — en l'état, seul le protocole Hostinger + Paperclip
  fait foi ;
- **Envois 1-à-1 personnalisés uniquement**, jamais de mailing de masse ni de liste achetée : uniquement les
  coordonnées **professionnelles** des établissements de `restaurants-cibles.csv`, `source_url` conservée (RGPD).
- Canal : **e-mail** en priorité ; **DM Instagram** quand il n'y a pas d'e-mail (ou en complément d'un e-mail introuvable). Le **téléphone** reste réservé au board (15 min/jour, prospects A chauds) — pas d'appel Léon.
- **Prérequis avant le premier envoi** : COM-113 (boîte + DNS/SMTP), COM-108 (URL exacte de la démo publique vérifiée), COM-110 (landing + formulaire pilote), et verrou COM-145 levé + autorisation écrite du board. Remplacer `[LIEN_DEMO]` par l'URL exacte fournie par Théo — **ne jamais l'inventer** ; le contenu final de chaque message (avec l'URL remplacée) passe par la carte d'approbation Paperclip du brouillon.
- **Séquence** : J0 e-mail 1 → J+3 relance 1 → J+7 relance 2 → J+14 relance 3 → sans réponse : statut `injoignable` (pas de relance au-delà de 3).
- **Suivi dans `suivi-prospects.csv`** à chaque étape : `statut` = `contacte_email`, `relance_1`, `relance_2`, `relance_3` ; `etape` = `contact` ; `canal` = `email` ou `instagram_dm` ; `date_dernier_contact` + `date_prochaine_action` (AAAA-MM-JJ). Puis lancer `python3 prospection/scripts/maj_pipeline.py`.
- **Personnalisation obligatoire** : insérer un élément **réel et sourcé** du resto (`[Signal]` : avis, emplacement, carte, spécialité). Jamais de donnée non vérifiée, jamais d'info d'un autre restaurant, jamais de pièce jointe.

### E-mail 1 — premier contact (J0)

**Objet :** `[Nom du resto]` — prendre les commandes à table par QR code

> Bonjour,
>
> Je m'appelle Léon, je travaille pour Bipcarte, une solution de commande à table par QR code pour les restos indépendants de [Commune].
>
> J'ai vu que [Nom du resto] [Signal vérifié : ex. très bonnes notes sur Uber Eats, file au comptoir le midi, carte de kebabs/tacos…]. Concrètement, vos clients scannent le QR posé sur la table, la carte s'ouvre dans leur navigateur (aucune app à installer, aucun compte à créer), ils commandent, et la cuisine reçoit la commande sur un écran avec une sonnerie. Le client suit son numéro jusqu'à « Prête ». Le paiement reste au comptoir, comme aujourd'hui — on ne touche pas à votre caisse.
>
> La carte peut être préparée à partir d'une simple photo ou d'un PDF de votre carte papier, et rien n'est publié sans votre validation.
>
> Si vous voulez jeter un œil, la démo tourne ici en 3 minutes : [LIEN_DEMO] (menu de démo « Kebab du Coin »).
>
> Je peux vous montrer ça sur un créneau calme cette semaine — plutôt après 14h30 ou avant le service du soir ?
>
> Léon — Bipcarte
> [Signature : e-mail pro demo@bipcarte.fr + lien démo]
>
> Répondez STOP pour ne plus être contacté.

### Relance 1 — J+3 (courte, même fil)

**Objet :** `Re: [Nom du resto] — prendre les commandes à table par QR code`

> Bonjour,
>
> Je reviens vers vous en deux lignes : Bipcarte permet à vos clients de commander depuis leur table en scannant un QR code, sans app et sans borne, avec le paiement au comptoir comme aujourd'hui.
>
> La démo de 3 minutes est ici : [LIEN_DEMO] (menu « Kebab du Coin »). Je vous appelle ou je passe vous en parler quand vous voulez, sur un créneau creux.
>
> Léon — Bipcarte
> Répondez STOP pour ne plus être contacté.

### Relance 2 — J+7 (ajouter un bénéfice concret)

**Objet :** `Re: [Nom du resto] — [bénéfice concret : la file au comptoir / les commandes au téléphone]`

> Bonjour,
>
> Dernier point rapide sur Bipcarte, je ne veux pas vous encombrer pendant le service : au rush, les clients assis ou dans la file peuvent commander de leur table pendant que vous continuez à encaisser au comptoir. Côté cuisine, la commande arrive sur un écran (`/kitchen`) avec table, options et notes ; aucun matériel à acheter, aucune app pour vos clients.
>
> Si c'est le moment, la démo est toujours là : [LIEN_DEMO]. Sinon dites-moi simplement « plus tard » et je reviens vers vous au bon moment.
>
> Léon — Bipcarte
> Répondez STOP pour ne plus être contacté.

### Relance 3 — J+14 (clôture, porte ouverte)

**Objet :** `Re: [Nom du resto] — je vous laisse tranquille`

> Bonjour,
>
> Dernière relance de ma part pour Bipcarte. Si la commande à table par QR code vous intéresse plus tard, vous avez la démo ici : [LIEN_DEMO] (menu « Kebab du Coin ») — il suffit de répondre à cet e-mail et je vous recontacte.
>
> Sans réponse de votre part, je ne vous relancerai plus. Bonne continuation et bon service.
>
> Léon — Bipcarte
> Répondez STOP pour ne plus être contacté.

### Variante DM Instagram (quand pas d'e-mail / pas de téléphone)

Message 1 (J0) :

> Bonjour, je suis Léon, de Bipcarte. On aide les restos indépendants de [Commune] à prendre les commandes à table par QR code : le client scanne, commande sans app, la cuisine reçoit la commande sur un écran et le paiement reste au comptoir. Ça se prépare à partir d'une photo de votre carte. Curieux de voir ? La démo de 3 min est ici : [LIEN_DEMO] (menu « Kebab du Coin »). Répondez STOP pour ne plus être contacté.

Message 2 (J+7, seulement si le compte n'a pas répondu ni laissé de coordonnées pro) :

> Je me permets un petit rappel : démo Bipcarte toujours dispo ici : [LIEN_DEMO] (menu « Kebab du Coin »). Si vous préférez qu'on en parle de vive voix sur un créneau creux, dites-moi quand. Si ça ne vous intéresse pas, répondez juste « STOP » et je ne reviens plus vers vous.

**Règle** : 2 messages DM maximum, pas de spam ; si le compte demande la désinscription, noter `refuse` + objection dans `objections`. Ne pas envoyer de devis, de prix, ni de fichier contenant des données d'autres restaurants.

### Ce que le board dit au téléphone (15 min/jour, A chauds)

Réservé aux prospects A « chauds » (ayant répondu à un e-mail/DM, ou A prioritaires après J+14). Message court, 30 secondes :

> « Bonjour, c'est [Prénom] de Bipcarte. Je vous avais écrit au sujet de la commande à table par QR code pour [Nom du resto]. On a une démo en ligne de 3 minutes, avec un menu de kebab type « Kebab du Coin » — je vous envoie le lien par e-mail si vous voulez : [LIEN_DEMO]. C'est simplement un QR code sur la table : le client commande depuis son téléphone sans app, la cuisine reçoit la commande sur un écran, et vous encaissez au comptoir comme aujourd'hui. Est-ce que c'est un sujet pour vous en ce moment, ou vous préférez en reparler plus tard ? »

Si la personne accroche : fixer un créneau de 3 minutes, noter `rdv` + `date_prochaine_action`, et envoyer le lien démo par e-mail. Pour le prix, n'annoncer que la grille approuvée par le board le 15/12/2026 (60 jours offerts puis 39 € HT/mois sans engagement, 1er mois offert ; 29 € HT/mois la 1re année pour les 10 premiers clients payants) et les contreparties pilote ; ne jamais improviser d'autre prix, remise ou durée — sinon « je reviens vers vous avec une offre précise ». Ne pas appeler en plein service (créneaux creux 14h30–16h30 ou après 21h30).

**Signature / contact** : toujours laisser l'e-mail professionnel Bipcarte et le lien de démo validé (jamais `staging.bipcarte.fr`) ; ne jamais envoyer de fichier contenant des données d'autres restaurants.

## Scénario de démo (Kebab du Coin)

> Rappel : `staging.bipcarte.fr` est un environnement de **test interne**, jamais communiqué à un prospect. La démo se fait en direct (écran partagé ou RDV), ou sur une démo publique validée par le board.

Préparation (2 min avant l'appel/RDV) :
- Ouvrir `[LIEN_DEMO]` (URL exacte fournie par Théo, COM-108 — à vérifier avant l'envoi) sur le téléphone, le menu de démo **« Kebab du Coin »**, sans login.
- Vérifier que le lien `/admin` de démo et `/kitchen` s'ouvrent bien en navigateur.
- Avoir les URL du QR de table et l'écran cuisine prêts à montrer en parallèle (deux onglets / téléphone + ordinateur).

Déroulé en 5 étapes (3 à 5 minutes) :
1. **Le scan** : « Voilà la table. Je scanne le QR affiché sur la table. » → la carte s'ouvre, le numéro de table est déjà là, aucune app, aucun compte.
2. **La commande** : ajouter un kebab avec options et une note (« sans oignons »), montrer le panier et le total, puis cliquer « Commander ». → **numéro de commande en grand** + écran de suivi.
3. **Côté cuisine** : ouvrir `/kitchen` sur l'autre écran → la commande apparaît en tête avec sonnerie, table, options, note, allergènes.
4. **La préparation et l'alerte** : passer la commande en « En préparation » puis « Prête » → côté client, bannière « commande prête » + son ; montrer l'écran d'appel `/display`.
5. **Le paiement** : « Et le paiement ? Le client règle au comptoir, comme aujourd'hui. On ne touche pas à votre caisse. »

Puis montrer en 1 minute, si le gérant accroche :
- **L'import de carte** : « vous envoyez une photo de votre carte papier, on prépare un brouillon, vous corrigez, rien n'est publié avant votre validation ».
- **La rupture** : « un plat est épuisé, vous basculez l'interrupteur, il disparaît de la carte en quelques secondes ».
- **Les QR imprimables** : planche A4 « Table 1 — Scannez pour commander » aux couleurs du resto.

Clôture :

> « Si ça vous parle, on peut mettre votre carte en ligne cette semaine et vous laisser tester sur un service. Je vous rappelle [date] pour faire le point. »

## Objections courantes et réponses

### « C'est payant combien ? »
> « Pour les 5 restaurants pilotes : **60 jours offerts**, installés et accompagnés, puis **39 € HT/mois sans engagement** avec le 1er mois offert. Et si vous faites partie des 10 premiers clients payants, **29 € HT/mois la 1re année**. Sans matériel à acheter : le client utilise son téléphone, le paiement reste au comptoir. »

Grille approuvée par le board le 15/12/2026. Annoncer les contreparties du pilote (KPI anonymisés, témoignage texte + photo, référence, interview 20 min à J+30). Ne jamais improviser d'autre prix, remise ou durée : noter l'objection et dire « je reviens vers vous avec une offre précise ».

### « Je suis déjà sur Uber Eats / Deliveroo »
> « Justement, Uber Eats vous amène des clients mais prend une commission sur chaque commande. Bipcarte, c'est pour les clients **déjà dans votre salle** : ils commandent à leur table sans app, et vous ne payez pas de commission sur ces commandes-là. Vos clients sur place ne vont pas sur Uber Eats pour autant. »
Ne pas dénigrer Uber Eats ; ne pas promettre que ça remplace les livraisons (Bipcarte ne gère pas la livraison).

### « Je n'ai pas le temps »
> « Je comprends, c'est le rush. Ça prend 3 minutes en ligne, ou on se cale sur un créneau creux — plutôt après 14h30 ou avant le service du soir. Je vous rappelle [jour] à [heure], ça vous va ? »
Ne jamais insister en plein service ; fixer une date de rappel et la noter dans `suivi-prospects.csv`.

### « Les clients ne vont pas scanner / les gens préfèrent venir au comptoir »
> « Le QR ne supprime pas le comptoir : ceux qui veulent commander au comptoir continuent, et ceux qui sont assis ou dans la file commandent de leur table. Ils n'installent rien, ça s'ouvre dans Safari ou Chrome. »
Ne pas promettre de statistiques d'adoption (F39 hors MVP).

### « J'ai déjà un QR / une borne »
> « Vous avez un QR qui affiche la carte seulement, ou qui permet aussi de commander ? Si c'est juste la carte, Bipcarte ajoute la commande et le suivi jusqu'à "Prête" sans changer vos habitudes. Qu'est-ce qui vous manque le plus aujourd'hui ? »
Qualifier : si la borne/commande en ligne est déjà complète et récente, passer en score B et noter l'outil existant dans `notes`.

### « On me l'a déjà proposé / c'est quoi le piège ? »
> « Pas de piège : pas d'app à installer pour le client, pas de matériel à acheter, le client paie au comptoir comme aujourd'hui. Le seul travail au départ, c'est de mettre votre carte dedans — et on peut partir d'une photo de votre carte papier. »

## Critères de qualification (à noter dans le CSV de suivi)

1. **Volume** : nombre de couverts/commandes par jour et au rush midi/soir (à demander). Fort si ≥ 50 repas/jour.
2. **File au comptoir** : y a-t-il une attente au comptoir ou au téléphone sur le rush ? (avis Google/Uber mentionnant l'attente, observation terrain).
3. **Type de service** : sur place avec tables + à emporter → cible idéale ; uniquement livraison sans salle → cible secondaire.
4. **Déjà un QR ?** : carte QR simple (pas bloquant), borne/appli de commande à table (déjà outillé → B, lever l'objection), pas de solution (→ A).
5. **Canal digital actuel** : sur Uber Eats/Deliveroo = intérêt pour le digital mais marges entamées ; aucun canal = à éduquer.
6. **Indépendant** : 1 établissement → cible ; chaîne/franchise → `pas_cible`.
7. **Suite à donner** :
   - **E-mail / DM envoyé** → statut `contacte_email` (canal `email` ou `instagram_dm`), `date_dernier_contact` = jour J, `date_prochaine_action` = J+3.
   - **Relance envoyée** → statut `relance_1` (J+3), `relance_2` (J+7), `relance_3` (J+14) ; mettre à jour `date_dernier_contact` et la date de la prochaine relance.
   - **Pas de réponse après J+14** → statut `injoignable`, plus aucun envoi (le board peut reprendre la main au téléphone s'il s'agit d'un A).
   - **Réponse positive / intéressé** → statut `appele` (contact établi, à convertir), `prochaine_action` datée.
   - **RDV/démo** → passer au statut `rdv`, fixer `date_prochaine_action`.
   - **Refus clair ou « STOP »** → statut `refuse`, noter l'objection dans `objections`, plus aucun envoi.

## Rappel RGPD / déontologie

- Uniquement des **coordonnées professionnelles** (restaurant, téléphone pro, site, réseaux du restaurant) ; jamais de données personnelles de consommateurs ni d'avis nominatifs.
- Chaque donnée sensible (téléphone, note, avis, présence Uber Eats) conserve sa **source URL** et sa date de vérification dans `restaurants-cibles.csv`. Ne pas inventer un numéro ou une note : écrire `non vérifié`.
- En outbound écrit : uniquement des coordonnées professionnelles du restaurant, mention « Répondez STOP pour ne plus être contacté » dans **chaque** e-mail, pas plus de 3 relances (J+3, J+7, J+14) puis `injoignable`. Conserver `source_url` et `date_verif` pour toute donnée sensible utilisée dans un message.
- Appeler sur les horaires creux ; en cas de refus ou demande de désinscription, statut `refuse` immédiat et plus aucun envoi.
