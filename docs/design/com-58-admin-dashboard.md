# COM-58 — Tableau de bord `/admin` et coque admin : améliorations UI (P2/P3)

Branche `design/COM-58-admin-dashboard-ui`. Aucun changement de route, d'authentification
ni de contenu métier.

## Problème → solution

Le tableau de bord `/admin` ne proposait qu'un titre et une phrase renvoyant au menu,
et la barre admin était une suite de liens bruts sans état actif ni cible tactile garantie.

- **En-tête admin** : logo Bipcarte (variante claire), navigation « Tableau de bord »,
  « Carte », « Tables » avec `aria-current="page"` sur l'onglet courant, « Déconnexion »
  en action séparée ; cibles ≥ 44 px, retour à la ligne propre à 360 px.
- **Tableau de bord** : quatre raccourcis explicites (Carte, Tables & QR, Importer ma carte,
  Voir la carte client) avec compteurs catégories / plats / tables actives ; état vide signalé par
  bandeau info (aucune table active, carte vide) ; si aucune table n'est active, le
  raccourci « Voir la carte client » renvoie vers la gestion des tables au lieu d'un lien mort.
  L'état est centralisé dans `AdminDashboardSummary` (`app/services/admin_dashboard_summary.rb`),
  construit par `Admin::DashboardController#index` : bandeaux, compteur de tables actives et
  aperçu client dérivent de la même source (`tables.active`), une table inactive n'est ni
  comptée ni ouvrable en aperçu.
- **Landmark et accessibilité** : lien d'évitement « Aller au contenu », `<main id="contenu">`
  unique porté par le layout admin (les vues posent leur propre conteneur `.admin-page` /
  `.admin-tables` / `.print-sheet`, plus aucun `<main>` imbriqué) ; flash rendus via
  `Ui::FlashComponent` (rôles `status` / `alert` conservés). L'onglet actif de la navigation
  est calculé par `Admin::NavigationHelper#admin_nav_active?`.
- **P3** : lien manifest PWA, favicons Bipcarte et `theme-color` déjà en place ; styles
  d'impression conservés (en-tête et lien d'évitement masqués à l'impression).

## Contrastes (AA)

- Lien actif : blanc sur `#c2410c` (5,18:1).
- Liens inactifs : `#14181f` sur blanc (17,8:1) ; survol `#9a3412` sur `#f7f8fa`.
- Textes secondaires : `#4b5565` sur blanc (7,5:1).
- Bandeaux d'état : `Ui::BannerComponent` (tokens succès / info / alerte / erreur).

## Fichiers

- `app/views/layouts/admin.html.erb` — coque admin (évitement, logo, nav active, flash, main).
- `app/views/admin/dashboard/index.html.erb` — raccourcis et états vides.
- `app/controllers/admin/dashboard_controller.rb` — construit l'état du tableau de bord.
- `app/services/admin_dashboard_summary.rb` — compteurs et aperçu client (source unique).
- `app/helpers/admin/navigation_helper.rb` — `admin_nav_active?` pour l'onglet courant.
- `app/assets/stylesheets/components/admin.css` — styles coque et tableau de bord.
- Vues admin : conteneur cohérent (`.admin-page`, `.admin-tables`, `.print-sheet`), plus de `<main>` local.
- Tests : `test/controllers/admin/dashboard_controller_test.rb`,
  `test/system/admin_dashboard_test.rb`, `test/integration/admin_authentication_test.rb`.

## Captures

Prises avec `Emulation.setDeviceMetricsOverride` (Chrome headless via selenium-webdriver) :
mobile 360×800 exactement (`innerWidth=360`, `scrollWidth=360`), desktop 1024×768.

- `docs/design/captures/COM-58/admin-mobile-avant.png`
- `docs/design/captures/COM-58/admin-mobile-apres.png`
- `docs/design/captures/COM-58/admin-desktop-avant.png`
- `docs/design/captures/COM-58/admin-desktop-apres.png`
