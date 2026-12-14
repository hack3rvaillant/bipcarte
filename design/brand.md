# Charte de marque Bipcarte — v1.0

> Auteur : Mila (designer senior). Ticket COM-46. Date : 15 décembre 2026.
> Périmètre : 20 features CŒUR (F26 incluse). Stack visuelle : Rails 8 / ERB / Hotwire / Propshaft pur — aucun build, aucune police ou image tierce.

---

## 1. La marque en trois phrases

- **Nom** : Bipcarte — la **« bíp »** de la commande prête.
- **Promesse** : commande à table par QR code pour fast-foods indépendants, **sans borne, sans app, sans matériel**.
- **Mot d'ordre** (écran de confirmation et bandeau de marque) : **« Commandez, on vous appelle. »**

**Ton de voix** — rapide, chaleureux, direct.

| On dit | On ne dit pas |
|---|---|
| « Commandez, on vous appelle. » | « Finalisez votre processus de commande. » |
| « C'est prêt ! » | « Votre commande a été finalisée. » |
| « Table 7 » | « Table n° 007 / identifiant de table » |
| « À régler au comptoir » | « Paiement requis » |
| « Ajouter un plat » | « Ajouter un article au panier » (trop technique) |
| Phrases courtes, verbe au présent, « vous » | Jargon : KDS, API, SaaS, PWA, back-office, ticket de caisse |

Règles éditoriales : pas de superlatifs vides, pas de chiffres inventés, pas de feature hors MVP promise, libellés en français simple, prix toujours en TTC avec centimes (`10,90 €`).

---

## 2. Logo

Fichiers dans `design/logo/` (SVG uniquement, aucun bitmap lourd) :

| Fichier | Usage | Dimensions |
|---|---|---|
| `bipcarte-logo-clair.svg` | Fond clair — en-tête landing, admin, documents | 248 × 64 |
| `bipcarte-logo-sombre.svg` | Fond sombre (`#0b0e14`, `#151a23`) — KDS, display | 248 × 64 |
| `bipcarte-mark.svg` | Symbole seul — en-tête carte client (34 px), favicon, planche QR | 64 × 64 |
| `bipcarte-favicon.svg` | Favicon 32 px (sans marge, coins arrondis 8) | 32 × 32 |
| `bipcarte-icone-pwa.svg` | Icône PWA 512 px « maskable » (fond plein bord, symbole en zone sûre 80 %) | 512 × 512 |

**Construction du symbole** : un carré braise `#c2410c` arrondi (rayon 16 sur 64), un « b » blanc (fût + cercle évidé), et une pastille « bip » jaune `#ffc53d` en haut à droite — le signal sonore de la commande prête. Le « b » ligature Bip + carte (le carré évoque un ticket/une carte).

**Règles d'usage**
- Zone de respiration : au moins la moitié de la hauteur du symbole autour.
- Taille minimale du symbole : 24 px (favicon 16 px lisible).
- Ne pas déformer, ne pas changer les couleurs, ne pas ajouter d'ombre, ne pas poser le logo clair sur fond sombre (utiliser la variante sombre).
- Le nom accessible du logo est toujours « Bipcarte » ; en HTML, `<img alt="Bipcarte">` ou `<svg role="img" aria-label="Bipcarte">`.
- Ne jamais écrire de texte utile dans une image ; le logo est la seule exception (titre SVG).

---

## 3. Palette

Tokens définis dans `app/assets/tailwind/application.css` (bloc `@theme` + `@layer base`, préfixe `--bip-*`, exposés aussi comme utilitaires Tailwind `bg-primary`, `text-ink`…).

### Couleurs de marque

| Rôle | Nom | Hex | Token | Contraste vérifié |
|---|---|---|---|---|
| Primaire (actions, prix, liens) | Braise | `#c2410c` | `--bip-color-primary` | 5,18:1 sur blanc (AA texte) |
| Primaire foncé (hover/active, texte sur clair) | Braise foncée | `#9a3412` | `--bip-color-primary-strong` | 7,31:1 sur blanc |
| Primaire très clair (fonds d'accent) | Braise claire | `#fff6ef` | `--bip-color-primary-soft` | 4,85:1 avec braise |
| Accent « pronto » | Bip | `#ffc53d` | `--bip-color-accent` | 11,27:1 sur encre ; 12,24:1 sur nuit — **réservé aux fonds sombres** (3,88:1 avec blanc : ne jamais écrire en blanc dessus) |

### Neutres

| Rôle | Hex | Token | Note |
|---|---|---|---|
| Texte principal | `#14181f` | `--bip-color-ink` | 17,79:1 sur blanc |
| Texte secondaire | `#4b5565` | `--bip-color-ink-soft` | 7,54:1 sur blanc |
| Désactivé / icônes | `#8a94a6` | `--bip-color-muted` | 3,06:1 — **jamais pour du texte porteur d'information** |
| Bordure | `#dce0e7` | `--bip-color-border` | |
| Surface | `#f7f8fa` | `--bip-color-surface` | |
| Surface forte | `#eef0f4` | `--bip-color-surface-strong` | |
| Fond | `#ffffff` | `--bip-color-bg` | |

### États

| État | Texte | Fond | Usage |
|---|---|---|---|
| Succès | `#0e7c4a` | `#e7f6ee` | Prête, confirmations, labels végétariens |
| Alerte | `#9a5b00` | `#fff4d6` | En préparation, notes, mentions « à régler » |
| Erreur | `#b42318` | `#fdecea` | Erreur réseau, rupture, suppression |
| Info | `#1d4ed8` | `#e8efff` | Reçue, bannières informatives |

### Mode sombre (KDS, display)

| Rôle | Hex | Token |
|---|---|---|
| Fond | `#0b0e14` | `--bip-dark-bg` |
| Surface carte | `#151a23` | `--bip-dark-surface` |
| Surface 2 | `#1e2531` | `--bip-dark-surface-2` |
| Bordure | `#2a3342` | `--bip-dark-border` |
| Texte | `#f5f7fa` | `--bip-dark-ink` |
| Texte doux | `#a9b3c4` | `--bip-dark-ink-soft` |

**Règles** : la couleur ne porte jamais une information seule (toujours un libellé : « Prête », « Épuisé »). Vérifier tout nouveau couple texte/fond à ≥ 4,5:1 (AA texte courant) et ≥ 3:1 pour les gros textes et éléments d'interface.

---

## 4. Typographie

**Pile système uniquement** (perf : 0 Ko de police, rendu natif, pas de FOUT) :

```
-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, "Noto Sans", sans-serif
```

Monospace pour les tokens/URL admin : `ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas, monospace`.

| Token | Rem | Taille | Usage |
|---|---|---|---|
| `--bip-text-xs` | 0.75 | 12 px | mentions, compteurs, métadonnées |
| `--bip-text-sm` | 0.875 | 14 px | kcal, aides, sous-titres |
| `--bip-text-md` | 1 | 16 px | texte courant, champs (≥ 16 px évite le zoom iOS) |
| `--bip-text-lg` | 1.125 | 18 px | nom de plat, sous-titre |
| `--bip-text-xl` | 1.375 | 22 px | titre de section |
| `--bip-text-2xl` | 1.75 | 28 px | titre d'écran |
| `--bip-text-3xl` | 2.25 | 36 px | gros titre |
| `--bip-text-display` | clamp | 72–144 px | **numéro de commande** (confirmation, suivi) |
| `--bip-text-display-xl` | clamp | 80–176 px | **numéro sur /display** |

Graisses : 400 courant, 600 medium, 700 bold, 800 black (numéros, titres de marque). Interlignes : 1,15 titres / 1,45 texte. Les nombres (prix, numéros, compteurs) utilisent `font-variant-numeric: tabular-nums`.

---

## 5. Grille, espacements, rayons, ombres

- **Grille mobile-first** : conteneur carte client 360–480 px (`--bip-container: 480px`), marges 16 px, colonne unique jusqu'à 720 px ; au-delà, grilles 2–3 colonnes (landing, admin).
- **Espacements** (base 4 px) : 4, 8, 12, 16, 20, 24, 32, 40, 48, 64 → `--bip-space-1..16`.
- **Cibles tactiles** : `--bip-tap-min: 44px` (48 px sur tablette/écrans staff) ; jamais un bouton plus petit, jamais un lien seul petit sur mobile sans zone cliquable.
- **Rayons** : 6 (petit), 10 (boutons/champs), 14 (cartes), 20 (bottom sheets/panneaux), 999 (pastilles).
- **Ombres** : `sm` (cartes), `md` (modales/planche), `sheet` (bottom sheet par le bas), `bar` (barre panier).
- **z-index** : sticky 10, barre panier 20, tiroir 40, overlay 60, toast 80.
- **Focus visible** : contour 3 px braise, offset 2 px, sur tous les éléments interactifs (jamais `outline: none` sans remplacement).
- **Mouvement** : 120 ms (état) / 220 ms (panneau), `ease-out` ; neutralisé par `prefers-reduced-motion`.

---

## 6. Composants de référence (visuels dans `design/maquettes/index.html`)

| Composant | Classe proposée | Règles |
|---|---|---|
| Bouton primaire | `.bip-btn .bip-btn--primary` | fond braise, texte blanc, 44 px min (52 px large), 10 px de rayon |
| Bouton secondaire | `.bip-btn--secondary` | blanc, bordure, texte encre |
| Pastille table | `.bip-table-pill` | noir, texte blanc, `Table` + numéro en gras 18 px |
| Pastille statut | `.bip-status-pill--received/preparing/ready` | fond doux + texte foncé + libellé texte |
| Carte plat | `.bip-dish` | photo 84 px, nom 18 px, prix braise foncé, kcal 12 px |
| Bottom sheet | `.bip-sheet` | monté du bas, poignée, max 88 % de hauteur |
| Prix | `.bip-price` | TTC avec centimes, tabular-nums, jamais coupé |
| Numéro de commande | `.bip-order-number` | clamp 72–144 px, poids 800, `#042` avec dièse |

---

## 7. Accessibilité (AA visée, vérifiée sur les maquettes)

- Contrastes : tous les couples texte/fond des maquettes ≥ 4,5:1 (sauf taille décorative).
- Libellés français explicites : chaque champ a un `<label>` visible ; icônes seules -> `aria-label`.
- Focus visible sur tous les interactifs ; ordre de tabulation naturel.
- Statuts en texte + couleur ; notes en texte préfixé « Note : ».
- Numéro de commande annoncé `aria-live="polite"` ; bannière prête `role="alert"`.
- `prefers-reduced-motion` respecté ; pas d'animation clignotante.
- Aucun texte dans les images (hors logo, qui a son `title`/`aria-label`).

---

## 8. Assets et contraintes

- **Zéro dépense** : aucune banque d'images, aucune police payante, aucun tracker. Aucun appel externe dans les maquettes ni dans l'app.
- **Images** : photos de plats fournies par le restaurateur (stockage ActiveStorage) ; placeholder = emoji ou aplat de surface, pas de bitmap lourd. Icônes : SVG inline simples (24 px) ou emoji système.
- **PWA** : `bipcarte-icone-pwa.svg` + `bipcarte-favicon.svg` ; réutiliser `/icon.png` et `/icon.svg` servis par Rails (à remplacer par ces SVG côté Théo/Nora si validé).
- **Poids** : chaque maquette HTML est autonome et légère (< 40 Ko), partage une seule feuille `maquettes.css`.
- **RGPD** : aucune donnée personnelle dans l'UI client (pas de compte, pas de PII), aucun formulaire de tracking.

---

## 9. Fichiers livrés

```
design/
  brand.md                                  cette charte
  handoff.md                                écarts Rails + composants + Stimulus + priorités
  logo/bipcarte-logo-clair.svg
  logo/bipcarte-logo-sombre.svg
  logo/bipcarte-mark.svg
  logo/bipcarte-favicon.svg
  logo/bipcarte-icone-pwa.svg
  maquettes/index.html                      sommaire + palette + composants
  maquettes/maquettes.css                   design system des maquettes (= tokens + composants .bip-*)
  maquettes/01-carte-client.html            ... 13-impression-tickets-80mm.html
  style-guide.md                            exemples d'utilisation des partials shared/ui
app/assets/tailwind/application.css         tokens CSS --bip-* + thème Tailwind v4 (production)
app/views/shared/ui/_*.html.erb             partials du design system (rendus par /styleguide)
```

Toute évolution de couleur, d'espacement ou de typo se fait **d'abord** dans `app/assets/tailwind/application.css`, puis se répercute dans `design/maquettes/maquettes.css` (copie du `:root`) et dans ce document.
