# Kit commercial pilote — Bipcarte (COM-135)

Kit prêt à imprimer et à partager pour les 5 restaurants pilotes ambassadeurs
(objectifs jalons 1 et 2, COM-88). Identité et tokens repris de `design/brand.md`
(braise `#c2410c`, encre `#14181f`, accent « bip » `#ffc53d`, pile système).
Aucun fichier externe, aucune police tierce, aucun traceur : tout est autonome.

## Fichiers livrés

| Fichier | Usage | Format |
|---|---|---|
| `offre-pilote-a4.pdf` (+ `.html` source) | 1 page « Offre pilote » à envoyer/remettre au gérant | A4 portrait, 1 page |
| `chevalet-qr-a4.pdf` (+ `.html` source) | Chevalet de table QR à plier en 2 (A5 debout, 210 × 148,5 mm) | A4 portrait, 1 page, recto/verso |
| `gabarit-cas-client-a4.pdf` (+ `.html` source) | Gabarit 1 page « Cas client » à remplir avec le 1er pilote | A4 portrait, 1 page |
| `partage-carre-1080.png` (+ `.html` source) | Visuel carré réseaux / WhatsApp / stories | 1080 × 1080 px |
| `partage-banniere-1200.png` (+ `.html` source) | Bannière de partage (LinkedIn, e-mail, Open Graph) | 1200 × 630 px |

Captures de contrôle (rendus des PDF) : `docs/design/captures/COM-135/`.

## Règles éditoriales et commerciales

- **Aucun prix** dans ces documents tant que l'approval tarification n'est pas
  approuvée : la seule formulation commerciale est **« Offre pilote — nous consulter. »**
  (aligné sur `docs/landing/brief.md` et `docs/landing/copy.fr.md` §8).
- **Quand le tarif est validé par le board**, ajouter une seule ligne dans la carte
  noire de pied de `offre-pilote-a4.html` (au-dessus du bloc contact) :
  `Tarif pilote : XX € TTC — [périmètre exact validé]`, puis régénérer le PDF.
  Mettre aussi la landing à jour dans le même commit pour rester cohérent.
- Promesse unique : **« Commandez, on vous appelle. »** Mention systématique
  **« À régler au comptoir »**. Aucune feature hors MVP promise (pas de paiement en
  ligne, pas de fidélité, pas de livraison, pas de borne).
- Deux champs entre crochets à remplacer avant diffusion de l'offre :
  `[Nom du contact]`, `[Téléphone]`, `[E-mail]`.

## Impression

- **Offre pilote** : A4 portrait, 100 %, marges intégrées (13–14 mm). 1 page.
- **Chevalet** : A4 portrait, 100 %, **sans marges supplémentaires** (le document gère
  0 mm ; sélectionner « Taille réelle / 100 % », pas « Ajuster à la page »).
  Plier le long de la ligne pointillée « Plier ici » au milieu de la feuille.
  Le verso est déjà pivoté à 180° : une fois plié, les deux faces se lisent à l'endroit.
  Le carré en pointillés (64 × 64 mm) est l'emplacement du QR : y coller ou imprimer
  le QR généré dans Admin › Tables › planche QR (même libellé « Scannez pour commander »,
  1 QR par table, zone blanche de 3,5 mm autour du QR). Écrire le n° de table sur la
  ligne « Table » (ou l'ajouter avant impression, un chevalet par table).
  Impression conseillée : papier épais 200–250 g/m² pour qu'il tienne debout.
- **Gabarit cas client** : A4 portrait, 1 page, à imprimer et remplir à la main
  (ou à compléter dans le HTML puis régénérer le PDF).

## Cas client — anonymisation

- Aucune donnée personnelle client (Bipcarte n'en collecte pas : pas de compte,
  pas de paiement en ligne).
- Ne publier des chiffres que validés avec le gérant, avec période de mesure.
- Verbatim uniquement avec accord écrit ; sinon « un fast-food à [ville] ».

## Régénérer les PDF et PNG

Prérequis : Google Chrome (ou Brave) en ligne de commande. Aucune dépendance projet.

```bash
cd docs/design/kit-commercial-pilote
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
for f in offre-pilote-a4 chevalet-qr-a4 gabarit-cas-client-a4; do
  "$CHROME" --headless=new --disable-gpu --no-pdf-header-footer \
    --print-to-pdf="$PWD/$f.pdf" "file://$PWD/$f.html"
done
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
  --window-size=1080,1080 --screenshot="$PWD/partage-carre-1080.png" "file://$PWD/partage-carre-1080.html"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
  --window-size=1200,630 --screenshot="$PWD/partage-banniere-1200.png" "file://$PWD/partage-banniere-1200.html"
```

## Points à arbitrer (Camille / board / Léon)

- Le contenu de l'offre reprend le §8 de `copy.fr.md` + la prise de commande par le
  personnel (F26). À valider par Camille avant diffusion aux 5 pilotes.
- Les coordonnées de contact sont des placeholders tant que Léon/Camille n'ont pas
  fixé le numéro et l'e-mail commerciaux.
- Le chevalet ne contient pas de QR réel (génération serveur via `TableQrCode`) :
  il fournit l'emplacement et reste cohérent avec la planche QR A4 (F32).
