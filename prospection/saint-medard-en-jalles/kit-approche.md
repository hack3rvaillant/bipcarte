# Kit d'approche commerciale — Bipcarte

Pour les restaurants indépendants de Saint-Médard-en-Jalles (kebabs, burgers, tacos, pizzas, sushi, snacks, rôtisseries, food-trucks sédentaires).
Vérifié contre `MVP_SPEC.md` et `decisions.json` (19 features CŒUR, version du 14/12/2026) : **ne rien promettre qui n'est pas dans la liste ci-dessous.**

## Ce que Bipcarte fait (MVP) — à dire

- Le client **scanne un QR code sur sa table** : la carte s'ouvre dans son navigateur, **sans app à installer ni compte à créer**.
- Il choisit ses plats, options, notes et envoie sa commande : il obtient un **numéro de commande en grand** et suit l'avancement (Reçue / En préparation / Prête) en temps réel.
- La cuisine reçoit les commandes sur un **écran KDS** dans un navigateur (`/kitchen`), avec sonnerie sur nouvelle commande, et le comptoir un écran de suivi.
- **Alerte « commande prête »** chez le client (bannière + son + vibration) et écran d'appel (`/display`) sur TV ou tablette.
- **Paiement au comptoir** : aucun paiement en ligne dans l'app, aucun compte Stripe à ouvrir.
- **Éditeur de carte** simple + **import de la carte papier/PDF** (brouillon relu et validé par le gérant avant publication), **rupture instantanée** (bouton « épuisé »), **QR codes imprimables** (planche A4 par resto, URL stable).
- Allergènes (14 INCO), kcal et labels (vegan, végétarien, sans gluten, halal) par plat.

## Ce que Bipcarte ne fait pas encore — à ne PAS promettre

- Pas de **paiement en ligne** (F09) ni de prépaiement / pourboire / split.
- Pas d'**app client**, pas de **fidélité**, pas de **statistiques**, pas de **réservation** (F37, F39, F36).
- Pas de **commande par le personnel sur son téléphone** (F26, hors spec tant que non tranchée).
- Pas de **ticket fiscal** : le ticket 80 mm est un **bon de préparation**, la TVA reste à la caisse existante.
- Pas de **marketplace / click & collect** ni de connexion Uber Eats/Deliveroo (F42).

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

## Email / WhatsApp type (après un premier contact ou pour une approche sortante)

**Objet :** Mettre fin à la file au comptoir — commande par QR sans app

> Bonjour [Prénom],
>
> Je suis Léon, de Bipcarte. J'ai vu que [Nom du resto] est un incontournable à Saint-Médard. On aide les restos indépendants à prendre les commandes à table via un simple **QR code** : le client scanne, commande dans son navigateur (aucune app à installer), votre cuisine reçoit la commande sur un écran et le client suit son numéro jusqu'à « Prête ».
>
> Pas de borne, pas d'app, pas de compte client, et le **paiement reste au comptoir** comme aujourd'hui. La carte se met en place à partir d'une **photo ou d'un PDF de votre carte papier**.
>
> Ça vous dirait une démo de 3 minutes ? Elle est en ligne ici : https://staging.bipcarte.fr (menu de démo « Kebab du Coin »).
> Je peux vous rappeler sur un créneau calme : jeudi après 14h30 vous convient ?
>
> Léon — Bipcarte

WhatsApp (version courte) :

> Bonjour [Prénom], Léon de Bipcarte. On équipe les restos indépendants de Saint-Médard pour **commander à table par QR sans app** : le client scanne, la cuisine voit la commande sur un écran, paiement au comptoir comme aujourd'hui. Pas de borne. Démo de 3 min ici : https://staging.bipcarte.fr (menu « Kebab du Coin »). Je peux vous montrer ça sur 10 minutes un jour creux ?

**Signature / contact** : toujours laisser un numéro professionnel Bipcarte et le lien de démo ; ne jamais envoyer de fichier contenant des données d'autres restaurants.

## Scénario de démo sur staging (Kebab du Coin)

Préparation (2 min avant l'appel/RDV) :
- Ouvrir https://staging.bipcarte.fr sur le téléphone, le menu de démo **« Kebab du Coin »**.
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
> « Vous avez une appli de caisse ou un abonnement borne aujourd'hui ? Nous, c'est une solution sans matériel dédié : le client utilise son téléphone, vous n'achetez rien. Le tarif dépend du nombre de tables — je préfère vous le détailler avec Camille selon votre volume. En attendant, la démo est gratuite et sans engagement. »

Ne jamais improviser un prix, un pourcentage ou une durée d'essai : noter l'objection et dire « je reviens vers vous avec une offre précise ».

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
   - **RDV/démo** → passer au statut `rdv`, fixer `date_prochaine_action`.
   - **Intéressé mais pas de créneau** → statut `appele`, `prochaine_action` datée.
   - **Refus clair** → statut `refuse`, noter l'objection dans `objections`.
   - **Pas répondu 2 fois** → `injoignable`, programmer une nouvelle tentative ou une visite.

## Rappel RGPD / déontologie

- Uniquement des **coordonnées professionnelles** (restaurant, téléphone pro, site, réseaux du restaurant) ; jamais de données personnelles de consommateurs ni d'avis nominatifs.
- Chaque donnée sensible (téléphone, note, avis, présence Uber Eats) conserve sa **source URL** et sa date de vérification dans `restaurants-cibles.csv`. Ne pas inventer un numéro ou une note : écrire `non vérifié`.
- Appeler sur les horaires creux, proposer un canal de désinscription à chaque email (« Répondez STOP pour ne plus être contacté »), ne pas relancer plus de 2 fois sans réponse.
