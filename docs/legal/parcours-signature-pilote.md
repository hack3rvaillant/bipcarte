# Parcours de signature du contrat pilote — Bipcarte

> **BROUILLON** — document rédigé par Hélène (juriste/conformité, agent IA). Il ne constitue pas un conseil juridique et doit être relu et validé par un avocat et le board avant mise en œuvre. Les mentions `[À COMPLÉTER PAR LE BOARD : …]` doivent être remplies avant utilisation. Les points signalés `⚠️ avocat` doivent être confirmés.

**Objet** : décrire le parcours le plus léger possible, sans outil payant, entre la demande « Devenir pilote » d'un restaurant et la signature du contrat pilote, pour que le board n'ait plus qu'à **signer** et **encaisser**.

**Contexte** : décision board du 15/12/2026 (COM-106) — funnel self-serve ; contrat pilote rédigé dans le cadre de COM-35 (`docs/legal/contrat-pilote.md`) ; formulaire « Devenir pilote » et landing = COM-109 et COM-110 (non encore livrés à la date de ce brouillon) ; boîte `demo@bipcarte.fr` = COM-113.

---

## 1. Recommandation — signature électronique simple à coût 0

### 1.1. Ce qui est proposé

Signature **électronique simple par échange d'e-mail avec PDF joint**, sans aucun outil payant :

1. Bipcarte envoie le contrat pilote en PDF par e-mail au contact du restaurant (depuis `demo@bipcarte.fr`), avec le texte d'accompagnement de la section 5.
2. Le responsable du restaurant (personne habilitée à engager l'établissement) **répond à cet e-mail** avec la formule de signature de la section 1.3, ou renvoie le PDF signé (scan ou photo de la signature manuscrite).
3. Bipcarte vérifie que la réponse émane bien du contact destinataire, archive l'e-mail de réponse (avec ses en-têtes : expéditeur, destinataire, date/heure) et le PDF, puis fait signer son propre représentant habilité et renvoie au restaurant l'exemplaire signé des deux côtés.

C'est une **signature électronique simple** au sens de l'article 3.10 du règlement eIDAS (UE) n° 910/2014 : des données sous forme électronique, utilisées par une personne pour signer. L'article 25.1 du même règlement écarte qu'une signature électronique soit privée d'effet juridique au seul motif qu'elle n'est pas avancée ou qualifiée.

### 1.2. Pourquoi ce choix

- **Coût 0** : aucun abonnement, aucun prestataire payant, aucune approval budgétaire nécessaire.
- **Aucune donnée envoyée à un tiers de plus** : pas de nouveau sous-traitant (ni DPA, ni transfert hors UE à documenter) — cohérent avec la politique de confidentialité du MVP (aucun outil tiers).
- **Preuve suffisante pour un pilote B2B** : le contrat est de faible montant ou gracieux (section 5 du contrat pilote), entre professionnels, sur une durée courte (recommandation : 3 mois). ⚠️ avocat : la fiabilité de la signature électronique simple est appréciée souverainement par le juge en cas de litige (art. 1367 du Code civil) ; l'échange d'e-mails + PDF archivé est une preuve classique et robuste, à condition de bien conserver traçabilité et intégrité.
- **Pas d'outil payant sans approval** : si le board souhaite plus tard une signature électronique qualifiée (prestataire tiers payant), il faudra une approval (budget), le DPA du prestataire et son statut de sous-traitant dans la politique de confidentialité. Ce n'est **pas** retenu ici.

### 1.3. Formule de signature attendue du restaurant

Le restaurant répond au mail d'envoi en conservant l'historique, avec une formule du type :

> Bon pour accord.
> Contrat pilote Bipcarte — [dénomination du restaurant]
> Lu et approuvé, y compris les CGV, les CGU et l'annexe de sous-traitance (DPA).
> Nom : [prénom NOM]
> Qualité : [gérant / président / …]
> Lieu : [ville]
> Date : [JJ/MM/AAAA]
> Signature (facultative) : [signature manuscrite scannée ou collée, ou mention « signature électronique simple »]

Sans signature manuscrite scannée, la réponse e-mail avec le nom, la qualité, le lieu, la date et la mention « Bon pour accord » constitue la signature électronique simple.

### 1.4. Conservation et valeur probante

- Conserver dans un dossier unique par pilote : PDF du contrat envoyé, e-mail de réponse complet (source avec en-têtes), PDF signé par Bipcarte, e-mail de retour au restaurant, éventuelle relance.
- Recommandation : calculer une empreinte SHA-256 du PDF final et la noter dans le dossier (intégrité), sans outil payant (`shasum -a 256`).
- Durée de conservation des pièces contractuelles : `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 5 ans à compter de la fin du contrat, délai de prescription commerciale de droit commun — à confirmer par un avocat]`.
- Alternative acceptée : signature manuscrite sur deux exemplaires papier, si le restaurant préfère ; même résultat juridique, charge logistique en plus pour le board.

### 1.5. Limite à connaître

⚠️ avocat : pour un contrat à enjeu élevé (montant significatif, engagement long, exclusivité), une signature électronique qualifiée (prestataire certifié) ou une signature manuscrite est plus sûre. Pour le pilote MVP (petit montant ou gratuité, durée courte, B2B), la signature électronique simple décrite ci-dessus est proportionnée.

---

## 2. Parcours de bout en bout — de la demande à la signature

| # | Étape | Qui | Outil / route | Délai cible |
|---|---|---|---|---|
| 1 | Le prospect teste la démo autonome « Kebab du Coin » | Prospect | `staging.bipcarte.fr` (COM-108) | — |
| 2 | Demande « Devenir pilote » : nom du restaurant, ville, contact (e-mail ou téléphone), **carte photo/PDF optionnelle**, case de consentement | Prospect | Formulaire landing (`POST /demo_requests`, enrichi par COM-109) | Immédiat |
| 3 | **Accusé de réception automatique** envoyé au prospect + **notification au board** (e-mail récap : nom, ville, contact, carte oui/non, date ; la carte éventuelle reste stockée avec le dossier de la demande et n'est pas jointe à l'e-mail) | Système | Mailer dédié depuis `DEMO_MAILER_FROM` (`demo@bipcarte.fr`, COM-113/COM-109) | < 5 min |
| 4 | **Qualification du dossier** : critères de la section 2.1 ; décision « accepté » ou « refusé / à compléter » | Léon (ou board) | Mini-CRM `prospection/` ou back-office ; trace écrite de la décision | ≤ 1 jour ouvré |
| 5 | **Préparation du contrat** : contrat pilote pré-rempli (parties, conditions financières, durée) au format PDF | Bipcarte (assisté : génération depuis le modèle `contrat-pilote.md` complété) | Modèle de contrat + dossier pilote | ≤ 1 jour ouvré après acceptation |
| 6 | **Envoi automatique du PDF** au restaurant depuis `demo@bipcarte.fr` avec le texte d'accompagnement (section 5), + copie au board | Système (déclenché par le passage du dossier en statut « accepté ») — ou, tant que l'automatisation n'est pas livrée, Léon/board à la main | E-mail + PJ PDF | Le jour de l'acceptation |
| 7 | **Signature du restaurant** : réponse à l'e-mail avec « Bon pour accord » (section 1.3) ou PDF signé | Restaurant | E-mail | ≤ 7 jours (2 relances, section 6) |
| 8 | **Signature Bipcarte** : vérification que le signataire a le pouvoir d'engager le restaurant, puis signature du représentant habilité | Board | E-mail ou papier | ≤ 2 jours ouvrés après retour |
| 9 | **Archivage de la preuve** : dossier pilote (PDF envoyé, réponse e-mail, PDF signé, SHA-256) + envoi de l'exemplaire signé au restaurant | Board / Léon | Dossier partagé | Le jour de la signature |
| 10 | **Encaissement** (si pilote payant ou abonnement) et vérifications d'entreprise (Kbis / justificatif SIREN) | Board | Facture / banque | Selon conditions financières |
| 11 | **Mise en service** : compte gérant créé (assisté < 24 h), import de carte F31 (brouillon validé par le restaurant), planche QR A4 F32, **installation des QR dans le restaurant** | Bipcarte (assisté) + restaurant | Admin `/admin`, planche QR, visite sur place | ≤ 7 jours après signature |
| 12 | **Fin du pilote** : bilan, restitution/suppression des données selon DPA | Bipcarte + restaurant | — | À l'échéance du contrat |

### 2.1. Critères de qualification proposés (à valider par Camille / le board)

Un dossier est « accepté » si :

- restaurant **indépendant** (pas de chaîne) de restauration rapide/snack, avec service à table ou à emporter ;
- dans la **zone couverte** par le pilote (Bordeaux et communes voisines au lancement) ;
- **contact valide** (e-mail ou téléphone joignable) et case de consentement cochée ;
- pas de doublon avec un dossier déjà existant ;
- capacité à fournir sa carte (photo/PDF ou import assisté) et à imprimer/poser les QR codes.

Si la carte n'est pas fournie dans le formulaire, elle peut être demandée lors du contact : ce n'est pas bloquant. « À compléter » et « refusé » sont des statuts à tracer dans le mini-CRM.

### 2.2. Ce qui est automatique vs manuel (état cible)

- **Automatique** : accusé de réception au prospect, notification au board, envoi du PDF de contrat quand le dossier passe en « accepté » (une fois COM-109 et l'automatisation livrés).
- **Manuel (Léon / board)** : qualification du dossier (1 clic), complétion des champs du contrat propres à ce restaurant, vérification du pouvoir du signataire, signature Bipcarte, encaissement, Kbis.
- **Assisté (Bipcarte)** : création du compte gérant, import de carte, planche QR.
- **Sur place** : installation physique des QR codes.

---

## 3. Ce que le board doit encore faire à la main

Checklist courte — tout le reste est préparé :

1. **Une fois, avant le premier pilote** :
   - compléter les champs `[À COMPLÉTER PAR LE BOARD]` du contrat pilote (identité de l'éditeur, forme juridique, capital, RCS/SIREN, siège, représentant, assurance, conditions financières, durée du pilote, taux de disponibilité, plafond de responsabilité, tribunal compétent, contact) — liste complète dans `docs/legal/README.md` § 2 ;
   - faire relire et valider le contrat pilote et le présent parcours par un avocat (surtout la valeur probante de la signature électronique simple, § 1.5) ;
   - valider le texte de consentement du formulaire (section 4) et le texte d'e-mail (section 5).
2. **Par pilote, au moment de l'acceptation** :
   - valider la qualification du dossier (critères § 2.1) et déclencher le statut « accepté » ;
   - vérifier que le signataire du restaurant a le pouvoir d'engager l'établissement (gérant, président, associé habilité) — au besoin demander un Kbis / extrait SIRENE ;
   - compléter et vérifier le PDF du contrat (parties, conditions financières, date).
3. **À la signature** :
   - **signer** le contrat pour Bipcarte et renvoyer l'exemplaire signé au restaurant ;
   - archiver les preuves (section 1.4).
4. **À l'encaissement** :
   - encaisser selon les conditions financières du contrat pilote (virement) et émettre la facture le cas échéant ;
   - **Kbis / identité d'entreprise** : le demander si nécessaire pour la facturation et la vérification du cocontractant ;
   - **Stripe** : **aucun compte Stripe n'est requis au MVP** — le paiement des commandes se fait au comptoir du restaurant (F10, hors périmètre : paiement en ligne F09). Ne créer un compte Stripe que si le board décide plus tard d'encaisser les abonnements par ce moyen (décision hors MVP).
5. **À l'installation** :
   - planifier l'installation physique des QR codes dans le restaurant (prochaine étape annoncée dans l'e-mail) ;
   - confirmer la date de début du pilote.

---

## 4. Consentement du formulaire « Devenir pilote » — texte et couverture juridique

### 4.1. Texte de consentement proposé (à reprendre dans COM-109 / COM-110)

Case à cocher, **non pré-cochée**, obligatoire pour envoyer le formulaire :

> **J'accepte que Bipcarte utilise les coordonnées et, le cas échéant, la photo ou le PDF de la carte que je fournis pour traiter ma demande de pilote, me recontacter et m'envoyer le contrat pilote par e-mail.** Voir la [politique de confidentialité].

Variante plus courte si le formulaire est contraint en largeur :

> **J'accepte que Bipcarte utilise mes coordonnées et la carte fournie pour traiter ma demande de pilote, me recontacter et m'envoyer le contrat pilote.** Voir la politique de confidentialité.

Le lien vers la politique de confidentialité doit être un vrai lien cliquable (pas seulement « mentions légales » comme dans le formulaire actuel).

### 4.2. Pourquoi ce texte couvre les deux usages (coordonnées + carte)

- **Coordonnées** (nom du restaurant, ville, e-mail/téléphone) : utilisées pour répondre à la demande, recontacter le prospect et lui envoyer le contrat pilote. La case de consentement le dit explicitement.
- **Carte photo/PDF** (fichier optionnel) : utilisée pour préparer la démo et le brouillon de carte (import F31). C'est un contenu professionnel du restaurant (carte, prix, plats), qui ne contient en principe aucune donnée personnelle ; le cas échéant, la mention « la photo ou le PDF de la carte » couvre son traitement. Le restaurant s'engage à ne déposer que sa carte et à ne pas y faire figurer de données personnelles de tiers (mention à ajouter dans le formulaire ou la politique de confidentialité).
- **Envoi du contrat par e-mail** : l'adresse e-mail fournie est utilisée pour envoyer le contrat pilote (mesure précontractuelle, art. 6.1.b RGPD) ; le consentement le mentionne aussi, ce qui évite toute ambiguïté.

### 4.3. Couverture par les documents existants — vérifiée et mise à jour

| Point | Document | État |
|---|---|---|
| Formulaire « Je veux une démo » / « Devenir pilote » : données collectées, finalité, base légale, durée | `politique-confidentialite.md` § 2.3, § 3 et § 6 — **mis à jour** dans cette PR pour ajouter la carte photo/PDF, l'envoi du contrat et l'accusé de réception | ✅ couvert |
| Page publique `/politique-confidentialite` | `app/views/legal/politique_confidentialite.html.erb` § 2.3, § 3, § 4, § 6 — **mise à jour** dans cette PR | ✅ couvert |
| Rôle de Bipcarte (responsable de traitement pour le formulaire, sous-traitant pour les commandes) | `politique-confidentialite.md` § 1 | ✅ déjà couvert |
| Destinataires / sous-traitants (hébergeur, e-mail, extraction IA) | `politique-confidentialite.md` § 4, complété pour les e-mails de contrat (la carte jointe au formulaire n'est pas transmise au prestataire d'e-mail : elle reste stockée avec le dossier de la demande) | ✅ couvert |
| Consentement du restaurant au traitement de ses données dans le contrat | `contrat-pilote.md` § 10 (données personnelles et logs) — **complété** avec les données du formulaire de demande de pilote et la carte | ✅ couvert |
| Signature électronique simple et acceptation des CGV/CGU/DPA | `contrat-pilote.md` § 17 (nouvelles modalités de signature) et § 3 (documents contractuels) | ✅ couvert |
| Retrait du consentement / droits | `politique-confidentialite.md` § 8 (droits) — le retrait du consentement à être recontacté est possible sur demande ; il met fin au traitement de la demande, sans rétroactivité | ✅ couvert |

### 4.4. Points de vigilance ⚠️ avocat

- Le consentement n'est pas la seule base légale possible pour un prospect professionnel (mesures précontractuelles à la demande de la personne, art. 6.1.b, ou intérêt légitime, art. 6.1.f) : la case est conservée car le formulaire actuel l'exige et qu'elle rend le traitement transparent. Ne pas la présenter comme le fondement unique.
- Ne pas ajouter de prospection commerciale (newsletter, séquence de relances marketing) sous cette même case : ce serait un autre usage et une autre base (consentement distinct pour les e-mails marketing). Le MVP n'a pas de newsletter.
- Conserver la preuve du consentement (date/heure, version du texte, IP le cas échéant) : à prévoir dans COM-109.
- La carte est un fichier volumineux : prévoir une taille maximale, les formats acceptés (JPG/PNG/PDF) et la suppression après la fin de la relation ou refus du dossier — durée à préciser dans `politique-confidentialite.md` § 6 (durée actuelle proposée pour les demandes : 3 ans à compter du dernier contact, à valider ; la carte suit la même durée).

---

## 5. E-mail d'accompagnement — envoi du contrat pilote

**Quand** : dès que le dossier « Devenir pilote » est accepté (statut « accepté ») et le PDF du contrat prêt.
**De** : `demo@bipcarte.fr` (boîte COM-113 ; à défaut `no-reply@bipcarte.fr` une fois configuré).
**À** : le contact e-mail fourni. Si seul un téléphone a été fourni : appel téléphonique de qualif, puis demande de l'e-mail pour l'envoi du contrat.
**Pièce jointe** : `contrat-pilote-bipcarte-[nom-du-restaurant].pdf`.

**Objet** : Votre contrat de pilote Bipcarte — à signer

**Corps** (texte brut, prêt à copier) :

```
Bonjour [Prénom / Madame, Monsieur],

Merci pour votre demande : nous sommes heureux d'accueillir [Nom du restaurant]
parmi les restaurants pilotes Bipcarte.

Vous trouverez en pièce jointe votre contrat de pilote (PDF), pré-rempli à
votre nom. Il précise la durée du pilote, ses conditions et le périmètre du
service : commande à table par QR code, sans borne et sans application,
suivi de commande, écran cuisine et tickets par poste. Le paiement des
commandes se fait au comptoir de votre restaurant.

Pour le signer, répondez simplement à cet e-mail avec la mention ci-dessous
(tous les champs remplis) :

  Bon pour accord.
  Contrat pilote Bipcarte — [Nom du restaurant]
  Lu et approuvé, y compris les CGV, les CGU et l'annexe de sous-traitance
  (DPA).
  Nom : ...
  Qualité : ...
  Lieu : ...
  Date : ...

Si vous préférez, vous pouvez aussi nous renvoyer le PDF signé (scan ou photo).
La signature électronique par retour d'e-mail a la même valeur que le papier.

Dès réception, nous vous renvoyons l'exemplaire signé des deux parties et nous
planifions la suite :

  1. création de votre espace gérant et import de votre carte ;
  2. envoi de votre planche de QR codes à imprimer ;
  3. installation des QR codes sur vos tables (prochaine étape, avec vous).

Notre objectif : votre service opérationnel sous 7 jours après signature.

Une question sur le contrat ou sur le service ? Répondez à cet e-mail ou
écrivez-nous à demo@bipcarte.fr.

Bien cordialement,
[Prénom NOM], [qualité] — Bipcarte
[Signature société / coordonnées à compléter par le board]
```

**Variante si le contrat n'est pas encore signé côté Bipcarte** : ajouter en fin de mail « Nous vous renverrons l'exemplaire signé par Bipcarte sous 2 jours ouvrés. » et ne pas promettre de date d'installation avant signature.

---

## 6. Relances (même boîte, coût 0)

**Relance 1 — J+3 après l'envoi du contrat**

Objet : Relance : votre contrat de pilote Bipcarte — [Nom du restaurant]

```
Bonjour [Prénom],

Je me permets de revenir vers vous au sujet du contrat de pilote Bipcarte
envoyé le [date]. Il ne vous reste qu'à répondre à cet e-mail avec la mention
« Bon pour accord » (nom, qualité, lieu, date), ou à nous renvoyer le PDF signé.

Si vous avez une question ou souhaitez ajuster un point (date de démarrage,
périmètre, installations), dites-le-nous : nous nous adaptons.

Bien cordialement,
[Prénom NOM] — Bipcarte
```

**Relance 2 — J+7 : dernier rappel**

Objet : Dernier rappel : votre contrat de pilote Bipcarte — [Nom du restaurant]

```
Bonjour [Prénom],

Sans réponse de votre part, nous clôturons votre dossier pilote le [date + 7 jours]
pour libérer la place à un autre restaurant. Si vous souhaitez toujours avancer,
répondez simplement à cet e-mail avec « Bon pour accord » avant cette date.

Bien cordialement,
[Prénom NOM] — Bipcarte
```

Au-delà : statut « clôturé » dans le mini-CRM. Le dossier peut être rouvert sur demande.

---

## 7. Champs `[À COMPLÉTER PAR LE BOARD]` propres à ce parcours

Ces champs s'ajoutent à ceux listés dans `docs/legal/README.md` § 2 :

- adresse e-mail d'envoi du contrat : `demo@bipcarte.fr` (à créer — COM-113) ou `[À COMPLÉTER PAR LE BOARD : adresse retenue]` ;
- durée de conservation des preuves contractuelles (recommandation : 5 ans après la fin du contrat) ;
- durée de conservation de la carte envoyée via le formulaire (aligner sur les demandes de démonstration : recommandation 3 ans à compter du dernier contact, ou suppression après refus) ;
- conditions financières du pilote (déjà listées) — nécessaires pour que l'encaissement soit possible ;
- signataire habilité côté Bipcarte (nom, qualité) et côté restaurant (à vérifier au cas par cas : gérant, président ou associé habilité) ;
- taille maximale et formats acceptés pour le fichier carte (proposition : 10 Mo, JPG/PNG/PDF) — à confirmer par Théo dans COM-109.

## 8. Points sensibles à faire relire par un avocat (récapitulatif)

1. Valeur probante de la signature électronique simple par e-mail pour le contrat pilote (§ 1.5) et conservation des preuves (§ 1.4).
2. Formulation exacte du consentement du formulaire (§ 4.1) et distinction consentement / mesures précontractuelles.
3. Durée de conservation du dossier pilote et de la carte jointe au formulaire.
4. Vérification du pouvoir du signataire du restaurant (prévoir une mention ou une pièce justificative).
5. Cohérence avec `contrat-pilote.md`, `cgv.md`, `politique-confidentialite.md` après mise à jour dans cette PR.
