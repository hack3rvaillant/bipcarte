# Style guide & design system Bipcarte — Tailwind CSS v4

> Auteur : Mila (designer senior) · ticket COM-47 · 15 décembre 2026.
> Référence visuelle vivante : route **`/styleguide`** (dev, test, staging ; 404 en production sauf gérant connecté).
> Charte de marque : `design/brand.md`. Maquettes : `design/maquettes/`. Handoff : `design/handoff.md`.

---

## 1. Stack et setup

| Élément | Choix |
|---|---|
| Moteur CSS | **Tailwind CSS v4** (CSS-first, pas de `tailwind.config.js`) |
| Intégration Rails | gem **`tailwindcss-rails` 4.7.0** → CLI standalone **sans Node/npm**, aucun `package.json` |
| Entrée | `app/assets/tailwind/application.css` (`@theme` + `@layer base` + `@layer components`) |
| Sortie | `app/assets/builds/tailwind.css` (ignorée par git, rebuild à chaque build) |
| Assets | Propshaft inchangé (`stylesheet_link_tag "tailwind"` + `stylesheet_link_tag :app` dans les layouts) |
| JS | Importmap / Hotwire inchangés — aucun plugin JS Tailwind |
| Polices / images | pile système, SVG locaux (`app/assets/images/brand/`), zéro appel externe |

Commandes :

```bash
bin/rails tailwindcss:build      # build ponctuel (minifié) → app/assets/builds/tailwind.css
bin/rails tailwindcss:watch      # rebuild à la volée en développement (ou bin/dev si Procfile.dev)
bin/rails assets:precompile      # appelle automatiquement tailwindcss:build (Docker/Kamal)
bin/rails db:test:prepare test   # idem : tailwindcss:build est enchaîné avant les tests (CI)
```

Ce qui est automatique : `assets:precompile` et `test:prepare` déclenchent `tailwindcss:build` (enhance de la gem) — donc `bin/rails test` et `bin/rails test:system` ; `db:test:prepare` seul ne déclenche pas le build (le task `test` dépend de `test:prepare`). Le `Dockerfile` (étape `build`, `SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile`) et la CI GitHub Actions (`bin/rails db:test:prepare test`) n'ont **pas** eu besoin de modification ; `tailwindcss-ruby` est verrouillé pour `x86_64-linux` et `arm64-darwin`.

### Preflight volontairement omis

Seuls `tailwindcss/theme.css` et `tailwindcss/utilities.css` sont importés — **pas** le preflight. Objectif : zéro régression visuelle sur les écrans existants (carte client, admin, cuisine) tant qu'ils ne sont pas convertis aux partials. Conséquence : dans les nouveaux écrans, prévoir les marges/box-sizing explicites (Tailwind `m-0`, `p-*`, etc.) ou utiliser les partials, qui le font déjà.

### Cascade et migration progressive

Les règles historiques (`application.css`, `tables.css`) sont **non-layerées** : en CSS, elles priment sur les utilitaires Tailwind (qui vivent dans `@layer utilities`). Pour convertir un écran existant :
1. remplacer les classes legacy par les partials `shared/ui` (qui portent leurs propres classes Tailwind) ;
2. supprimer les règles legacy correspondantes de `application.css` / `tables.css` (ou les déplacer dans `@layer components` dans `app/assets/tailwind/application.css`).

Ne pas charger de préflight ni réécrire tous les écrans dans ce ticket.

---

## 2. Tokens (source de vérité : `app/assets/tailwind/application.css`)

Les variables `--bip-*` de `design/brand.md` sont déclarées dans `@layer base`, puis exposées à Tailwind via `@theme inline` :

| Groupe | Variables `--bip-*` | Utilitaires Tailwind générés |
|---|---|---|
| Marque | `--bip-color-primary`, `-strong`, `-soft`, `--bip-color-accent` | `bg-primary`, `text-primary-strong`, `bg-primary-soft`, `bg-accent`, `text-accent` |
| Neutres | `--bip-color-ink`, `-ink-soft`, `-muted`, `-border`, `-surface`, `-surface-strong`, `-bg` | `text-ink`, `text-ink-soft`, `text-muted`, `border-border`, `bg-surface`, `bg-bg` |
| États | `--bip-color-success/warning/danger/info` + `-soft` | `bg-success-soft`, `text-success`, `text-danger`, `border-warning/30`… |
| Mode sombre | `--bip-dark-bg/surface/surface-2/border/ink/ink-soft` | `bg-night`, `bg-night-surface`, `text-night-ink`, `border-night-border` |
| Typo | `--bip-font-sans`, `--bip-font-mono`, `--bip-text-xs…display-xl`, `--bip-leading-*` | `font-sans`, `font-mono`, `text-xs`…`text-display-xl`, `leading-tight`, `leading-normal` |
| Rayons | `--bip-radius-sm/md/lg/xl/pill` | `rounded-sm/md/lg/xl/full` |
| Ombres | `--bip-shadow-sm/md/sheet/bar` | `shadow-card`, `shadow-modal`, `shadow-sheet`, `shadow-bar` |
| Divers | `--bip-container`, `--bip-tap-min`, `--bip-z-*`, durées | `max-w-client`, `min-h-11` (44 px), `z-10/20/40/60/80` |

Espacements : l'échelle Tailwind par défaut est déjà en base 4 px (`p-4` = 16 px) et correspond à `--bip-space-*`. Cibles tactiles : `min-h-11` / `size-11` = 44 px (les boutons, champs et steppers des partials l'appliquent par défaut).

`app/assets/stylesheets/design_tokens.css` a été **supprimé** : il est remplacé par ce bloc unique (aucun doublon). `design/maquettes/maquettes.css` conserve sa copie `:root` pour rester autonome.

---

## 3. Composants — partials `app/views/shared/ui/`

Convention : **aucune logique métier** dans un partial ; tout arrive par des `locals` (valeurs par défaut sûres). Les classes Tailwind sont écrites en clair dans les partials (scannées par Tailwind via `@source`).

### 3.1 `Ui::ButtonComponent` — bouton

Composant obligatoire (COM-68/69) : `app/components/ui/button_component.rb` + `button_component.html.erb`, rendu par `render Ui::ButtonComponent.new(...)`. L'ancien partial `shared/ui/_button` n'est plus utilisé.

Arguments : `label`, `variant` (`:primary` `:secondary` `:ghost` `:danger` `:danger_ghost`), `size` (`:sm` `:md` `:lg`), `disabled`, `loading`, `href` (rend un lien), `block`, `type`, `id`, `data`, `aria_label`, `classes`.

```erb
<%= render Ui::ButtonComponent.new(label: "Commander", variant: :primary, size: :lg, block: true) %>
<%= render Ui::ButtonComponent.new(label: "Ajouter un plat", variant: :secondary) %>
<%= render Ui::ButtonComponent.new(label: "Retour", variant: :ghost) %>
<%= render Ui::ButtonComponent.new(label: "Supprimer", variant: :danger) %>
<%= render Ui::ButtonComponent.new(label: "Supprimer", variant: :danger_ghost) %>
<%= render Ui::ButtonComponent.new(label: "Envoi…", loading: true) %>
<%= render Ui::ButtonComponent.new(label: "Désactivé", disabled: true) %>
<%= render Ui::ButtonComponent.new(label: "Voir la carte", href: "/r/bipcarte/t/abc", variant: :secondary) %>
```

États : défaut, hover/active (couleur), focus clavier (`bip-focus` : contour braise 3 px, offset 2 px), disabled (`opacity-60`, `cursor-not-allowed`, attribut `disabled`), loading (`spinner` + `aria-busy="true"`). Toutes tailles ≥ 44 px (`min-h-11`, lg = 52 px). Un bouton inactif avec `href` rend un `<button disabled>` (pas de navigation). `:danger_ghost` est la variante destructrice secondaire (texte et bordure `danger`, fond transparent) pour les actions de ligne, à réserver aux suppressions secondaires confirmées par `data-turbo-confirm`.

Pour un `button_to` (qui porte son propre `<form>` et ne peut pas passer par `render`), réutiliser les mêmes classes via `Ui::ButtonComponent.button_classes(variant:, size:, block:, classes:)` : `BASE` (`min-h-11`, `bip-focus`) y est inclus, donc la cible tactile 44 px reste garantie et contrôlée par `DesignSystemTapTargetsTest`.

### 3.2 `_badge` et `_status_pill`

```erb
<%= render "shared/ui/badge", label: "Vegan", tone: :success %>
<%= render "shared/ui/badge", label: "Halal", tone: :info, dot: true %>
<%= render "shared/ui/badge", label: "Sans gluten", tone: :warning, size: :sm %>
<%= render "shared/ui/badge", label: "Score A", tone: :success %>
<%= render "shared/ui/badge", label: "Score B", tone: :warning %>
<%= render "shared/ui/badge", label: "Score C", tone: :danger %>

<%= render "shared/ui/status_pill", status: :received %>   <!-- Reçue (info) -->
<%= render "shared/ui/status_pill", status: :preparing %>  <!-- En préparation (warning) -->
<%= render "shared/ui/status_pill", status: :ready %>      <!-- Prête (succès) -->
<%= render "shared/ui/status_pill", status: :served %>     <!-- Servie (neutre) -->
```

Tons disponibles : `:neutral`, `:primary`, `:success`, `:warning`, `:danger`, `:info`. Le libellé texte est toujours présent (la couleur ne porte jamais seule l'information). `Ui::BadgeComponent` accepte `classes:` pour ajouter un hook de style/test (`item-label`, `option-group-required`…).

### 3.3 `_card`, `_alert`, `_flash`, `_empty_state`, `_spinner`

```erb
<%= render "shared/ui/card", title: "Table 7", subtitle: "Carte du Kebab du Coin" do %>
  <p class="m-0 text-sm text-ink-soft">Contenu de la carte.</p>
<% end %>

<%= render "shared/ui/alert", variant: :success, title: "Commande envoyée", message: "Commandez, on vous appelle." %>
<%= render "shared/ui/alert", variant: :danger, title: "Il manque une option", message: "Choisissez au moins une taille." %>

<%= render "shared/ui/flash", flash: flash %>
<%= render "shared/ui/empty_state", title: "Aucune commande en cours",
      description: "Commandez depuis la carte : on vous appelle dès que c'est prêt.",
      icon: "🍽️", action_label: "Voir la carte", action_href: "#carte" %>
<%= render "shared/ui/spinner", size: :md, label: "Chargement…" %>
```

`_alert` : `role="status"` pour info/succès, `role="alert"` pour warning/danger. `_flash` lit `notice` / `alert` (ou passe directement `notice:` / `alert:`). `_empty_state` : `title`, `description`, `icon`, `action_label`, `action_href`.

### 3.4 Formulaires : `_input`, `_textarea`, `_select`, `_checkbox`, `_switch`, `_quantity_stepper`

```erb
<%= render "shared/ui/input", name: "dish_name", label: "Nom du plat", value: "Kebab galette",
      hint: "Tel qu'il apparaît sur la carte." %>
<%= render "shared/ui/input", name: "price", label: "Prix TTC (€)", inputmode: "decimal",
      error: "Indiquez un prix avec deux décimales." %>
<%= render "shared/ui/input", name: "slug", label: "Adresse", value: "/r/kebab", disabled: true %>

<%= render "shared/ui/textarea", name: "description", label: "Description", rows: 3, maxlength: 120 %>
<%= render "shared/ui/select", name: "station", label: "Poste", include_blank: "Choisir un poste",
      options: [["Grillade", "grill"], ["Friture", "fry"], ["Boissons", "drinks"]], selected: "grill" %>

<%= render "shared/ui/checkbox", name: "allergens_checked", label: "Allergènes vérifiés (F15)", checked: true %>
<%= render "shared/ui/switch", name: "sold_out", label: "Épuisé aujourd'hui (F28)",
      hint: "Le plat reste visible mais ne peut plus être commandé." %>

<%= render "shared/ui/quantity_stepper", name: "quantity", value: 1, min: 1, max: 9, label: "Quantité" %>
```

États : défaut, focus visible, disabled, erreur (`error:` → `aria-invalid="true"` + message lié par `aria-describedby`), aide (`hint:`). Champs 16 px (`text-md`), hauteur ≥ 44 px (`Ui::TextareaComponent` transmet `data:` au `<textarea>` pour brancher Stimulus). Placeholder en `text-ink-soft` (#4b5565, 7,54:1 sur blanc, AA) — `text-muted` (#8a94a6, 3,06:1) est réservé aux éléments désactivés/icônes. Le stepper rend des boutons `−`/`+` de 44 px (`aria-label` « Diminuer »/« Augmenter ») ; brancher Stimulus via `data:` et les locals `decrement_action` / `increment_action` (ex. `"cart#decrement"`).

### 3.5 `_bottom_sheet` et `_modal`

`<dialog>` natif : Échap, focus et `::backdrop` gérés par le navigateur. Le partial ouvre le dialogue par l'attribut `open` ; en usage réel, un contrôleur Stimulus (ou `dialog.showModal()`) pilote l'ouverture. `Ui::BottomSheetComponent` accepte `data:` / `aria:` (transmis à `<dialog>`) et `title_tag:` (balise du titre, `:h2` par défaut ; `:h3` dans une section qui porte déjà un `h2`).

```erb
<%= render "shared/ui/bottom_sheet", id: "item-options-42", title: "Kebab galette", subtitle: "10,90 €" do %>
  <!-- groupes d'options (min/max/obligatoire), note, stepper, bouton Ajouter -->
<% end %>

<%= render "shared/ui/modal", id: "confirm-delete-7", title: "Retirer ce plat ?",
      description: "Le plat sera retiré de la carte publique immédiatement." do %>
  <div class="flex justify-end gap-3">
    <%= render Ui::ButtonComponent.new(label: "Annuler", variant: :secondary) %>
    <%= render Ui::ButtonComponent.new(label: "Retirer", variant: :danger) %>
  </div>
<% end %>
```

Dans `/styleguide`, `inline: true` + `open: true` affichent l'aperçu sans superposition. En production, ne pas passer `inline`.

### 3.6 `_tabs`, `_topbar`, `_table`

```erb
<%= render "shared/ui/tabs", label: "Période", items: [
      { label: "Aujourd'hui", href: "/admin/commandes", active: true },
      { label: "Hier", href: "/admin/commandes?jour=hier" }
    ] %>

<%= render "shared/ui/topbar", title: "Carte", subtitle: "Kebab du Coin · Table 7", back_href: "/" %>
<%= render "shared/ui/topbar", title: "Cuisine", subtitle: "12 commandes en cours", dark: true %>

<%= render "shared/ui/table", caption: "Commandes du jour",
      headers: ["Numéro", "Table", "Statut", "Total"],
      rows: [["#042", "Table 7", "Prête", "24,50 €"], ["#041", "Table 3", "En préparation", "12,90 €"]] %>
```

`_table` : défilement horizontal sur mobile, en-têtes `<th scope="col">`, première colonne en `<th scope="row">`, état vide intégré (`empty_title`, `empty_text`).

### 3.7 `_price` et `_order_number`

```erb
<%= render "shared/ui/price", amount: 10.9, size: :lg, ttc: true %>   <!-- 10,90 € TTC -->
<%= render "shared/ui/price", amount: 24.5, size: :xl, ttc: true %>

<%= render "shared/ui/order_number", number: "042" %>                              <!-- #042, clamp 72–144 px, aria-live -->
<%= render "shared/ui/order_number", number: 42, label: "Prête", dark: true, size: :xl %>  <!-- /display -->
```

Prix : `number_to_currency` (virgule décimale, espace milliers), `tabular-nums`, jamais coupé (`whitespace-nowrap`). Numéro : `number` complété à 3 chiffres si numérique, annoncé `aria-live="polite"` par défaut (`announce: false` pour le suivi persistant si le statut est déjà annoncé).

---

## 4. Impression — ticket cuisine 80 mm (F23) et planche QR A4 (F32)

Classes dans `app/assets/tailwind/application.css` :

- `.bip-ticket-80mm` — largeur 80 mm, police monospace, noir sur blanc ; en `@media print` : `page: ticket` + `@page ticket { size: 80mm auto; margin: 0; }`.
- `.bip-sheet-a4` — feuille A4 portrait 210 × 297 mm, padding 10 mm ; `page: sheet` + `@page sheet { size: A4 portrait; }`.
- `.print-hidden` — masque un élément à l'impression (`display: none !important`).
- `.print-area` — isole une zone imprimable.
- Utilitaires Tailwind `print:` disponibles (`print:hidden`, `print:block`…).

Partials d'exemple (maquettes d'impression, sans logique) :

```erb
<%= render "shared/ui/print_ticket_80mm", order_number: "042", table_label: "Table 7",
      round_label: "Tour 1", station: "Grillade",
      lines: [{ qty: 1, name: "Kebab galette", options: ["Grande", "Sauce algérienne"], note: "Sans oignons" }] %>

<%= render "shared/ui/print_qr_sheet_a4", labels: [
      { table: "Table 1", url: "/r/bipcarte/t/abc123", svg: raw_qr_svg }
    ] %>
```

`_print_qr_sheet_a4` attend `svg:` en `ActiveSupport::SafeBuffer` (SVG généré localement par `TableQrCode`, jamais de contenu utilisateur) ; 12 étiquettes max (3 × 4) par feuille A4.

---

## 5. Accessibilité (AA)

- Contrastes validés dans `design/brand.md` : texte courant ≥ 4,5:1, éléments d'interface ≥ 3:1. L'accent `#ffc53d` reste réservé aux fonds sombres (`text-accent` sur `bg-night`).
- Focus visible : `bip-focus` (contour braise 3 px, offset 2 px) sur tous les interactifs.
- Cibles ≥ 44 px (`min-h-11`, `size-11`) sur boutons, champs, cases, switch, stepper, onglets et fermetures de dialogues.
- Libellés français visibles ; `aria-label` sur les icônes seules (« Fermer », « Retour », « Diminuer la quantité »…).
- Erreurs liées par `aria-describedby` + `aria-invalid`; statuts en texte + couleur ; `role="alert"` sur la bannière « prête » et les alertes warning/danger.
- `motion-reduce:animate-none` sur le spinner ; durées neutralisées par `prefers-reduced-motion`.
- Aucun texte dans les images (hors logo, qui porte un `alt="Bipcarte"`).

---

## 6. Style guide vivant — `/styleguide`

- Route : `GET /styleguide` (`StyleguideController`, layout `styleguide`).
- Accès : libre en développement, test et staging (staging déjà couvert par le Basic Auth `STAGING_PROTECTED`). En **production** : `404` pour un visiteur anonyme, accessible à un gérant connecté. `meta robots noindex`.
- Contenu : sommaire français + toutes les variantes/états (défaut, disabled, loading, erreur, vide, dialogue ouvert, impression 80 mm/A4).
- Test : `test/controllers/styleguide_controller_test.rb` (accès hors prod, 404 en prod anonyme, accès gérant en prod, présence des partials, feuille Tailwind liée sur l'accueil).

---

## 7. Ce qui n'est pas fait / suite

- **Pas de refonte des écrans existants** dans ce ticket : la carte client, `/kitchen`, `/display`, `/staff` (COM-34) et `/admin` gardent leurs styles actuels ; la feuille Tailwind est chargée sans preflight, donc aucun impact visuel attendu.
- **Nouveaux écrans** (F26 `/staff`, import F31, landing COM-43) : utiliser les partials `shared/ui` dès leur conception.
- **Intégration progressive** des écrans M2–M4 : voir `design/handoff.md` (ticket à ordonnancer par Théo pour Nora).
- **Docs projet** : Théo met à jour `MVP_SPEC.md` §8 (Tailwind v4 via `tailwindcss-rails` autorisé, toujours pas de Node/React/Next) et `decisions.json` (entrée décision board du 14/12/2026).
