# Spécification technique — intégration de la landing Bipcarte

- **Auteur** : Théo (CTO), 14 décembre 2026 — relu à partir de `docs/landing/brief.md` et `docs/landing/copy.fr.md` (Camille, COM-33).
- **Destinataire** : Nora (engineer) — ticket d'intégration Paperclip `M4 — Landing Bipcarte : intégration Rails 8`.
- **Jalon** : **M4** (avant mise en prod pilote, `MVP_SPEC.md` §11). La prod `bipcarte.fr` ne part qu'après validation board du staging (COM-31).
- **Source des textes** : `docs/landing/copy.fr.md` fait foi, au mot près. En cas de divergence entre cette spec et le copy pour un libellé, le copy gagne ; en cas de divergence sur un comportement, cette spec gagne.
- **Stack** : Rails 8 uniquement — ERB, Hotwire/Turbo, Propshaft, Importmap, PostgreSQL, Solid Queue. Aucun `package.json`, aucun `node_modules`, aucun build Node, aucune dépendance externe, aucune nouvelle gem.

---

## 1. Périmètre exact du ticket

### 1.1 À livrer

1. Landing publique `/` (remplace la vue placeholder `app/views/home/index.html.erb`), servie par `HomeController#index` existant.
2. Pages statiques `/mentions-legales` et `/cgu` (gabarits à trous du copy §12).
3. Feuille de style dédiée `app/assets/stylesheets/landing.css` (Propshaft), mobile-first 360 px.
4. Formulaire « Je veux une démo » : modèle `DemoRequest` + table, controller `DemoRequestsController#create`, validation serveur, honeypot, rate-limit, consentement, notification e-mail via Action Mailer/Solid Queue.
5. SEO/OG/canonical par environnement (`noindex` staging, rien de `bipcarte.fr` sur staging), `public/og-image.png` optionnel.
6. Accès staging sans HTTP Basic sur `/` uniquement (plus les 3 routes publiques et le POST du formulaire) — `/admin`, `/kitchen`, `/display`, `/r/*` restent protégés.
7. Tests : modèle, mailer, requêtes/intégration, système Capybara, protection staging, perf/SEO de base.

### 1.2 Hors périmètre (ne pas faire dans ce ticket)

- Pas d'interface admin de consultation des demandes de démo (ticket ultérieur si besoin ; la table suffit au MVP).
- Pas de tarification, pas de changement de texte, pas de testimonial, pas de logo client, pas de vidéo, pas de carrousel.
- Aucun traceur (GA, Matomo, Plausible, Pixel, Hotjar…), aucune bannière cookie, aucune police/CDN externe.
- Pas de nouveau gem (Rails 8 fournit `rate_limit`, Action Mailer et Solid Queue est déjà configuré).
- Ne pas toucher aux features produit existantes (carte, commande, kitchen, admin) hors du strict nécessaire.

---

## 2. Routes (`config/routes.rb`)

Conserver `root "home#index"` et ajouter :

```ruby
root "home#index"

# Pages légales (gabarits à trous, copy §12)
get "mentions-legales", to: "legal#mentions_legales", as: :legal_notice
get "cgu", to: "legal#terms", as: :terms

# Formulaire de demande de démo (POST uniquement)
resources :demo_requests, only: :create
```

- `POST /demo_requests` → `DemoRequestsController#create`. Pas de `new`/`edit`/`index` public.
- Les ancres `#probleme`, `#comment-ca-marche`, `#fonctionnalites`, `#compatibilite`, `#pour-qui`, `#offre-pilote`, `#faq`, `#demo` sont des `id` de sections dans la vue `/`, pas des routes.

---

## 3. Contrôleurs

### 3.1 `HomeController#index`

- `allow_unauthenticated_access` (déjà présent) + `layout "landing"`.
- `before_action` qui positionne `@demo_request = DemoRequest.new` (utilisé par le partiel du formulaire).
- La vue `app/views/home/index.html.erb` doit pouvoir être rendue **aussi** depuis `DemoRequestsController#create` en cas d'erreur de validation (statut 422), avec `@demo_request` portant les erreurs : prévoir `render "home/index"` sans dépendance à des variables propres à `HomeController`. Le partiel du formulaire prend `demo_request` en local (`render "demo_requests/form", demo_request: @demo_request || DemoRequest.new`).

### 3.2 `LegalController`

- `allow_unauthenticated_access`, `layout "landing"`.
- Actions `mentions_legales` et `terms`, vues `app/views/legal/mentions_legales.html.erb` et `app/views/legal/terms.html.erb`.
- Contenu strictement celui de `copy.fr.md` §12, **sans inventer aucune valeur** : les `[...]` restent visibles tant que le board ne les a pas fournis (voir §10).

### 3.3 `DemoRequestsController#create`

- `allow_unauthenticated_access`, `layout "landing"`.
- Rate-limit (Rails 8 `ActionController::RateLimiting`, même mécanique que `Admin::SessionsController`) :

```ruby
# Backpressure : 5 demandes de démo par IP et par tranche de 10 minutes.
rate_limit to: 5, within: 10.minutes, only: :create,
  by: -> { request.remote_ip },
  with: -> { redirect_to root_path(anchor: "demo"), status: :see_other,
             alert: "Vous avez envoyé trop de demandes récemment. Réessayez dans quelques minutes ou écrivez-nous à #{helpers.landing_contact_email}." }
```

  Le cache est `solid_cache_store` en prod, `memory_store` en test (`Rails.cache.clear` déjà fait dans le `setup` de `test_helper.rb`).
- `create` :

```ruby
def create
  @demo_request = DemoRequest.new(demo_request_params)

  # Honeypot rempli : succès factice, aucune écriture, aucun e-mail.
  if @demo_request.spam?
    return redirect_to_landing_success
  end

  if @demo_request.save
    notify_demo_request(@demo_request)   # ne doit jamais faire échouer la requête (§6)
    redirect_to_landing_success
  else
    render "home/index", status: :unprocessable_entity
  end
end
```

  - `redirect_to_landing_success` = `redirect_to root_path(anchor: "demo"), status: :see_other, notice: "Merci ! Votre demande est bien enregistrée. Nous vous recontactons sous 1 jour ouvré au numéro ou à l'adresse indiqués. À très vite !"`.
    **Statut `:see_other` (303) obligatoire** : Turbo n'accepte pas un 302 sur un POST.
  - `demo_request_params` : `params.require(:demo_request).permit(:restaurant_name, :city, :contact, :message, :consent, :site_web)` — `site_web` est le honeypot, autorisé à passer mais jamais persisté.
  - Le `notice`/`alert` est affiché **en tête de la section `#demo`** de la page d'accueil (là où l'ancre `#demo` atterrit), dans un conteneur `aria-live="polite"`. En succès, le formulaire n'est plus affiché (ou est remplacé par le bandeau de succès) ; en erreur 422, la page complète est ré-rendue avec les valeurs saisies conservées et les messages d'erreur.

---

## 4. Modèle `DemoRequest`

### 4.1 Migration (strong_migrations actif)

```ruby
create_table :demo_requests do |t|
  t.string  :restaurant_name, null: false
  t.string  :city,            null: false
  t.string  :contact,         null: false
  t.text    :message
  t.boolean :consent,         null: false, default: false
  t.timestamps
  t.index :created_at
end
```

Pas d'IP, pas de user-agent, pas de token : minimisation RGPD (l'IP ne sert qu'au rate-limit en mémoire/cache, jamais persistée).

### 4.2 Validations (messages français exacts de `copy.fr.md` §10)

| Règle | Message |
|---|---|
| `restaurant_name` présent | « Indiquez le nom de votre restaurant. » |
| `restaurant_name` ≤ 120 car. | « Le nom du restaurant dépasse 120 caractères. » |
| `city` présent | « Indiquez votre ville. » |
| `city` ≤ 120 car. | « La ville dépasse 120 caractères. » |
| `contact` présent | « Indiquez un téléphone ou un e-mail pour que l'on vous recontacte. » |
| `contact` ≤ 160 car. | « Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone. » |
| `contact` format valide | « Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone. » |
| `message` ≤ 1000 car. (facultatif) | « Votre message dépasse 1000 caractères. » |
| `consent` accepté (`acceptance: true`) | « Merci de cocher la case pour que nous puissions vous recontacter. » |

Format de `contact` (`validate :contact_must_be_phone_or_email`) :

- `value = contact.to_s.strip`
- si `value.include?("@")` → valide si `value.match?(URI::MailTo::EMAIL_REGEXP)` ;
- sinon → valide si `value.match?(/\A\+?[0-9 ().-]+\z/)` **et** `value.gsub(/\D/, "").length.between?(8, 15)` (téléphone FR plausible, espaces/points/tirets/parenthèses tolérés ; `+33…` accepté).

Autres règles :

- `before_validation` : `strip` de `restaurant_name`, `city`, `contact` (et `message` : `strip` ou `nil` si vide).
- `attr_accessor :site_web` + `def spam?; site_web.present?; end`.
- `consent` est un booléen : la case doit être cochée (valeur `"1"`/`true`).

---

## 5. Vue et structure de la page `/`

### 5.1 Layout `app/views/layouts/landing.html.erb`

Nouveau layout dédié (utilisé par `HomeController`, `LegalController`, `DemoRequestsController`) :

- `<!DOCTYPE html>` + `<html lang="fr">` ;
- `<head>` : `charset`, `viewport` (`width=device-width,initial-scale=1`), `csrf_meta_tags`, `csp_meta_tag`, favicons existants (`/icon.png`, `/icon.svg`), `stylesheet_link_tag "landing"` (Propshaft : fichier `app/assets/stylesheets/landing.css`, aucune compilation, aucun manifest) + `stylesheet_link_tag :app` si les variables/composants existants sont réutilisés — au minimum `landing.css` doit être autonome pour la page ;
- `javascript_importmap_tags` (Turbo déjà en place ; le formulaire doit fonctionner aussi sans JS) ;
- `yield :head` ; titre par défaut + `yield :title` ; meta description via `content_for :meta_description` ;
- SEO par environnement via `LandingHelper` (§7) ;
- skip-links (« Aller au contenu », « Aller au formulaire de démo »), `<%= render "home/header" %>`, `<main id="contenu"><%= yield %></main>`, `<%= render "home/footer" %>`.

Le layout `application.html.erb` n'est **pas** modifié (les autres espaces ne doivent pas changer de `<head>`).

### 5.2 Sections de `app/views/home/index.html.erb`

Dans l'ordre exact du brief §5.2, chacune avec son `id` :

| Ordre | Section | `id` | Contenu attendu (copy §) |
|---|---|---|---|
| 0 | En-tête | — | marque Bipcarte (lien `/`), nav ancres, CTA « Je veux une démo » → `#demo` (sticky discret sur mobile : barre simplifiée avec le CTA) (copy §1) |
| 1 | Hero | — | eyebrow, `h1` unique, sous-titre, 2 CTA, 3 puces de réassurance, visuel léger HTML/CSS/SVG inline avec `alt` fourni (copy §2) |
| 2 | Problème | `probleme` | h2, chapeau, 3 cartes (copy §3) |
| 3 | Solution en 3 étapes | `comment-ca-marche` | h2, chapeau, 3 étapes, bandeau « Commandez, on vous appelle. », lien → `#demo` (copy §4) |
| 4 | Fonctionnalités | `fonctionnalites` | h2, chapeau, 12 blocs (copy §5) |
| 5 | Compatibilité | `compatibilite` | h2, chapeau, 4 lignes, note « bon de préparation / pas justificatif fiscal » (copy §6) |
| 6 | Pour qui / pas pour qui | `pour-qui` | h2, chapeau, 2 listes, phrase de bascule (copy §7) |
| 7 | Offre pilote | `offre-pilote` | h2 « Offre pilote — nous consulter. », texte, 5 puces, bouton → `#demo` (copy §8) |
| 8 | FAQ | `faq` | h2, 10 questions/réponses en `<details>/<summary>` (sans JS obligatoire) (copy §9) |
| 9 | CTA final + formulaire | `demo` | h2 « Je veux une démo », sous-titre, 3 puces, bandeau flash `aria-live`, formulaire (copy §10) |
| 10 | Pied de page | — | colonne marque, liens `/mentions-legales`, `/cgu`, contact, © 2026 (copy §11) |

### 5.3 Formulaire `app/views/demo_requests/_form.html.erb`

- `form_with model: demo_request, url: demo_requests_path, method: :post, data: { turbo: true }` (Turbo natif pour l'état d'envoi, aucun Stimulus maison requis).
- Champs et attributs exacts du copy §10 : `restaurant_name`, `city`, `contact`, `message` (textarea rows=4), `consent` (checkbox `required`), `site_web` (honeypot : conteneur masqué en CSS `display:none` + `tabindex="-1"` + `autocomplete="off"` + `aria-hidden="true"`, **aucun label visible**).
- Chaque champ a un `<label for>` visible, `required` côté HTML pour les 4 champs obligatoires (validation client), `maxlength` exacts, `autocomplete` exacts.
- En erreur : résumé en tête de formulaire (« Merci de corriger les champs ci-dessous. ») + message sous chaque champ, relié par `aria-describedby`, messages exacts du §4.2 ; `aria-invalid="true"` sur les champs en erreur ; valeurs saisies conservées (hors honeypot).
- Bouton : `form.submit "Envoyer ma demande de démo", data: { turbo_submits_with: "Envoi en cours…" }`.
- Mention sous le bouton exacte du copy §10.
- Le bandeau de succès (copy §10) est affiché dans un conteneur `role="status" aria-live="polite"` ; en succès, le formulaire est masqué/remplacé (le bandeau suffit).

### 5.4 Accessibilité et responsive (à vérifier par test ou revue)

- `h1` unique par page ; hiérarchie `h2`/`h3` sans saut.
- Cibles tactiles ≥ 44 px (`.btn`, liens de nav, champs, checkbox) ; contraste AA (vérifier les couleurs de `landing.css` : encre `#1a1a1a` sur `#ffffff`/`#f6f5f1`, accent unique repris de l'app, focus visible `:focus-visible`).
- Mobile-first 360 px : une colonne jusqu'à 720 px, 2 colonnes au-delà, `max-width` de lecture ~72 caractères ; aucun débordement horizontal (`overflow-x` interdit : vérifier avec un test système ou une revue CSS ciblée, `* { min-width: 0 }` / `max-width: 100%` sur les médias).
- `prefers-reduced-motion` respecté ; micro-transitions CSS only.
- Erreurs jamais signalées uniquement par la couleur (texte + icône SVG inline).
- Police système uniquement (`font-family` du copy §6), aucune `@font-face`, aucun `@import` externe.

### 5.5 Interdits de contenu (piège à connaître)

Le copy inclut volontairement des négations (« Pas de SMS », « Vous faites du paiement en ligne… ? — Pas aujourd'hui », « Vous cherchez un programme de fidélité » dans la liste « Ce n'est pas pour vous »). **Un test naïf de mots interdits global échouerait.** Le test de non-régression de contenu doit donc vérifier uniquement des motifs sans ambiguïté, par exemple :

- absence de `€`, de `%` chiffré promotionnel, de « à partir de », « par mois », « /mois », « essai gratuit », « abonnement » ;
- absence de `Stripe`, `Google Analytics`, `Matomo`, `Plausible`, `Hotjar`, `Pixel` ;
- absence de liens/téléchargements vers l'App Store / Play Store ;
- absence de mention de `staging.bipcarte.fr` ou d'identifiants ;
- et, à l'inverse, présence des 10 questions de la FAQ et des 12 blocs fonctionnalités (comptage par `data-*` ou titres attendus).

La vérification sémantique du §4.2 (périmètre produit) reste une relecture humaine/Inès, pas un grep.

---

## 6. Notification e-mail (Action Mailer + Solid Queue)

- Générer `app/mailers/demo_request_mailer.rb` :

```ruby
class DemoRequestMailer < ApplicationMailer
  default from: ENV.fetch("DEMO_MAILER_FROM", "no-reply@bipcarte.fr")

  def notify(demo_request, to:)
    @demo_request = demo_request
    mail(to: to, subject: "Nouvelle demande de démo — #{demo_request.restaurant_name}")
  end
end
```

- Template texte `app/views/demo_request_mailer/notify.text.erb` : nom du restaurant, ville, contact, message (ou « — »), date de la demande (`created_at`), identifiant `#id`. Aucun lien de staging.
- Dans `DemoRequestsController` :

```ruby
def notify_demo_request(demo_request)
  recipient = ENV["DEMO_NOTIFICATION_EMAIL"].to_s.strip
  return if recipient.blank?

  DemoRequestMailer.notify(demo_request, to: recipient).deliver_later
rescue => e
  Rails.logger.error("DemoRequest ##{demo_request.id} : notification non programmée (#{e.class}: #{e.message})")
end
```

- **Règle d'or** : la demande est enregistrée **avant** la notification ; un échec d'envoi ou d'enqueue (SMTP non configuré, `DEMO_NOTIFICATION_EMAIL` absent) ne fait jamais échouer la requête et **ne perd jamais la demande**. Pas d'adresse en dur, aucun secret dans le HTML.
- Pas d'e-mail de confirmation au visiteur (le brief ne le promet pas).
- Aucun réglage SMTP dans ce ticket : la config d'envoi de prod/staging (variables `DEMO_NOTIFICATION_EMAIL`, `DEMO_MAILER_FROM`, SMTP) est du ressort deploy/Théo ; la spec exige seulement que l'absence de ces variables soit non bloquante.
- Test mailer : destinataire/sujet/contenu, et test contrôleur : `assert_enqueued_emails 1` quand `DEMO_NOTIFICATION_EMAIL` est défini (stub ENV proprement puis restauration), `assert_enqueued_emails 0` + demande tout de même persistée quand il est vide.

---

## 7. SEO / Open Graph / environnements (`app/helpers/landing_helper.rb`)

```ruby
module LandingHelper
  PRODUCTION_HOST = "https://bipcarte.fr"

  def staging_protected?
    ENV["STAGING_PROTECTED"] == "true"
  end

  def landing_indexable?
    !staging_protected?
  end

  def landing_canonical_url(path = request.path)
    "#{PRODUCTION_HOST}#{path == "/" ? "/" : path}"
  end

  def landing_contact_email
    ENV["LANDING_CONTACT_EMAIL"].presence || "[EMAIL_CONTACT]"
  end

  def landing_og_image_available?
    File.exist?(Rails.public_path.join("og-image.png"))
  end
end
```

- `<title>` et `<meta name="description">` exactement ceux du copy §0 (`home/index` : titre « Bipcarte — Commande à table par QR code, sans borne ni app » ; meta description du §0).
- En prod-like (`!staging_protected?`) : `<link rel="canonical" href="https://bipcarte.fr/">`, `og:type=website`, `og:site_name=Bipcarte`, `og:locale=fr_FR`, `og:title`, `og:description`, `og:url=https://bipcarte.fr/`, `og:image=https://bipcarte.fr/og-image.png` **seulement si le fichier existe** (+ `og:image:width=1200`, `:height=630`, `:alt`), `twitter:card=summary_large_image`.
- En staging (`STAGING_PROTECTED=true`) : `<meta name="robots" content="noindex, nofollow">`, **aucun** canonical, **aucun** `og:url`/`og:image` vers `bipcarte.fr`, aucun `og:url` du tout. Le header `X-Robots-Tag: noindex, nofollow` existant est conservé.
- `robots.txt` (`public/robots.txt`) : prod → `User-agent: *` + `Allow: /`. Le staging reste protégé par Basic + `X-Robots-Tag` + meta noindex (pas de `Disallow` conditionnel nécessaire).
- JSON-LD : **facultatif**, à omettre au MVP (aucun avis/note inventé ; `Organization` seul toléré si strictement identique au visible). Ne pas ajouter `FAQPage` si le sérialiseur exige des champs non visibles.
- `og-image.png` (1200×630) : si le board valide un placeholder au MVP, le fichier est déposé dans `public/og-image.png` ; tant qu'il est absent, la balise `og:image` n'est pas émise (pas d'image cassée).

---

## 8. Accès staging sans HTTP Basic (`app/controllers/application_controller.rb`)

Le mécanisme `protect_staging` (Basic auth + `X-Robots-Tag` quand `STAGING_PROTECTED=true`) est conservé, avec une **allowlist de chemins publics** :

```ruby
# Chemins publics de la landing : démo/validation board sur staging sans Basic.
# Tout le reste (/admin, /kitchen, /display, /r/*, /manifest…) reste protégé.
STAGING_PUBLIC_PATHS = %w[/ /mentions-legales /cgu /demo_requests].freeze

def protect_staging
  return unless ENV["STAGING_PROTECTED"] == "true"

  response.headers["X-Robots-Tag"] = "noindex, nofollow"
  return if request.path == "/up" || STAGING_PUBLIC_PATHS.include?(request.path)

  authenticate_or_request_with_http_basic("Bipcarte staging") do |username, password|
    expected_user = ENV.fetch("STAGING_BASIC_AUTH_USER", "")
    expected_password = ENV.fetch("STAGING_BASIC_AUTH_PASSWORD", "")

    ActiveSupport::SecurityUtils.secure_compare(username.to_s, expected_user) &
      ActiveSupport::SecurityUtils.secure_compare(password.to_s, expected_password)
  end
end
```

- Le `X-Robots-Tag` est posé **avant** le retour : `/` en staging reste noindex.
- Allowlist exacte sur `request.path` (pas de préfixe) : `/admin`, `/admin/*`, `/kitchen`, `/display`, `/r/:slug/t/:token`, `/r/:slug/o/:id`, `/manifest`, `/service-worker`, assets restent en 401 sans Basic.
- `POST /demo_requests` est dans l'allowlist pour que le formulaire fonctionne sur staging ; la protection anti-abus y est assurée par le rate-limit + honeypot (pas par le Basic, retiré du public par conception).
- Mettre à jour `test/integration/staging_protection_test.rb` : le test « root requires basic auth » devient « root is public on staging and still noindex » ; ajouter `/mentions-legales`, `/cgu`, `POST /demo_requests` publics, et `/kitchen`, `/display`, `/admin`, `/r/x/t/y` toujours 401 sans Basic.
- Aucune URL, aucun identifiant de staging dans le HTML rendu, les OG, le sitemap ou les e-mails.

---

## 9. Tests attendus (TDD : rouge → vert, cf. `QUALITE.md`)

### 9.1 Modèle — `test/models/demo_request_test.rb`
- valide avec les 5 champs obligatoires + consentement ;
- refuse chaque champ obligatoire manquant avec le message français exact ;
- refuse les longueurs au-delà de 120/120/160/1000 ;
- accepte un e-mail valide, un téléphone FR (`06 12 34 56 78`, `+33 6 12 34 56 78`), refuse `abc`, un e-mail sans domaine, un nombre < 8 chiffres, `contact` avec lettres hors e-mail ;
- `message` vide accepté ;
- `consent` non coché refusé ;
- `spam?` true si `site_web` rempli ;
- `strip` des champs (espaces autour de `restaurant_name`, `city`, `contact`).

### 9.2 Mailer — `test/mailers/demo_request_mailer_test.rb`
- `notify` : destinataire, sujet, corps contient nom/ville/contact/message ;
- contrôleur : `DEMO_NOTIFICATION_EMAIL` défini ⇒ 1 e-mail en file ; absent ⇒ 0 e-mail et demande quand même créée.

### 9.3 Requêtes — `test/integration/demo_requests_test.rb`
- `POST /demo_requests` valide ⇒ 303 vers `/#demo` (ou `/demo` anchor), `DemoRequest.count` +1, fond/affiché le message de succès après follow_redirect ;
- invalide ⇒ 422, page de la landing ré-affichée, message « Merci de corriger les champs ci-dessous. », erreur par champ, valeurs conservées ;
- honeypot rempli ⇒ 303 succès, **aucune** ligne créée, **aucun** e-mail en file ;
- rate-limit : 5 POST valides acceptés, le 6e ⇒ redirection/alerte (aucune 6e création, message exact du copy §10) ;
- le rate-limit est par IP (`REMOTE_ADDR` distinct ⇒ compteur distinct) ;
- CSRF : `ActionController::InvalidAuthenticityToken` en l'absence de token (comportement Rails standard) ou test équivalent.

### 9.4 Requêtes — `test/integration/landing_page_test.rb` (nouveau fichier d'intégration, complète l'existant)
- `GET /` ⇒ 200 ; `<html lang="fr">` ; `<title>` et `meta description` exacts du copy §0 ;
- un seul `h1` ; les sections et ancres présentes dans l'ordre `probleme < comment-ca-marche < fonctionnalites < compatibilite < pour-qui < offre-pilote < faq < demo` ;
- textes clés du copy présents (hero, mot d'ordre, 12 blocs, 10 questions FAQ, footer) ;
- CTA hero et header pointent sur `#demo` ; skip-links présents ; `aria-live` présent ;
- labels du formulaire exacts ; `maxlength`/`autocomplete` exacts ; honeypot masqué (`tabindex="-1"`, `aria-hidden="true"`, `autocomplete="off"`) ;
- aucune ressource externe : `assert_no_match %r{(src|href)="https?://}, body` en filtrant les seules URLs autorisées (`https://bipcarte.fr/…`, JSON-LD éventuel) ; pas de `fonts.googleapis`, `cdn`, `google-analytics`, `@import url(http)` ;
- test de poids : `response.body.bytesize < 100_000` (HTML+CSS de la page) ;
- contenu interdit (§5.5) : pas de `€`, « à partir de », « par mois », « Stripe », « App Store », « Play Store », « staging.bipcarte.fr » ;
- SEO prod-like : `link[rel=canonical][href="https://bipcarte.fr/"]`, `og:url`, `og:type`, `og:site_name`, `og:locale` ; `og:image` uniquement si `public/og-image.png` existe ;
- SEO staging (`STAGING_PROTECTED=true`, message Basic valide) : `meta[name=robots][content="noindex, nofollow"]`, pas de canonical, pas de `og:url`, pas de `bipcarte.fr` dans le head ;

### 9.5 Pages légales — `test/integration/legal_pages_test.rb`
- `GET /mentions-legales` et `GET /cgu` ⇒ 200, `h1` attendu, titres de sections présents, `[RAISON_SOCIALE]`/`[HEBERGEUR_NOM]`/`[DUREE_CONSERVATION_DEMANDES]` présents (gabarit), liens footer `/mentions-legales` et `/cgu` fonctionnels, `lang="fr"`.

### 9.6 Système Capybara — `test/system/landing_demo_flow_test.rb`
- `driven_by :rack_test` (existant) : parcours mobile — visiter `/`, voir le `h1` du hero, cliquer « Je veux une démo » (aller à `#demo`), remplir restaurant/ville/contact/message, cocher le consentement, cliquer « Envoyer ma demande de démo », voir le bandeau de succès ; la demande existe en base ;
- second parcours : soumettre sans rien ⇒ rester sur le formulaire, voir « Merci de corriger les champs ci-dessous. » et les messages par champ ; remplir correctement ⇒ succès ;
- remplir le honeypot (champ masqué, accessible via Capybara avec `Capybara.ignore_hidden_elements = false` ou équivalent) ⇒ succès affiché, aucune ligne créée ;
- mettre à jour l'ancien `test/system/landing_page_test.rb` (`h1` n'est plus « Bipcarte » mais le titre du hero du copy §0 ; adapter l'assertion au texte exact).

### 9.7 Staging — `test/integration/staging_protection_test.rb`
- cf. §8 (root/légales/POST démo publics sans Basic sur staging, toujours `noindex`, reste du site en 401).

### 9.8 Non-régression
- La suite existante reste verte : `bin/rails test` (cliquet SimpleCov 90 % lignes / 60 % branches + `refuse_coverage_drop`), `NO_COVERAGE=1 bin/rails test:system`, ou `bin/rails test:all`.

---

## 10. Points à trancher par le board (Nora : ne rien inventer, utiliser les ENV/placeholders)

| # | Point | Comportement d'ici décision |
|---|---|---|
| 1 | Adresse de réception des demandes (`DEMO_NOTIFICATION_EMAIL`) | lue dans l'ENV ; vide ⇒ pas d'e-mail, demande stockée ; proposer au board une adresse dédiée |
| 2 | Durée de conservation RGPD (`[DUREE_CONSERVATION_DEMANDES]`) | placeholder visible dans `/mentions-legales` ; proposition : 12 mois après le dernier contact, purge à prévoir (ticket ultérieur) |
| 3 | E-mail de contact public (`LANDING_CONTACT_EMAIL`, `[EMAIL_CONTACT]`) | placeholder `[EMAIL_CONTACT]` affiché si l'ENV est absent (interdit en prod) |
| 4 | Identité légale, directeur de publication, RCS, TVA | gabarits à trous du copy §12 — COM-30 (INPI) / COM-35 (juriste) |
| 5 | Hébergeur exact (nom, adresse, téléphone) | ligne hébergeur en placeholder ; VPS `187.124.40.70`, fournisseur à confirmer par le board |
| 6 | `og-image.png` 1200×630 | balise `og:image` omise tant que le fichier est absent ; placeholder accepté au MVP si fourni |
| 7 | Tarification | aucune ; « Offre pilote — nous consulter. » uniquement |

**Bloquant prod** : la mise en production publique `bipcarte.fr` est interdite tant que les `[...]` des mentions légales / CGU et `[EMAIL_CONTACT]` sont visibles (à revérifier avant COM-31).

---

## 11. Definition of Done (Nora)

- [ ] Tests écrits d'abord (rouge → vert) ; les 9 fichiers de tests du §9 passent.
- [ ] `bin/rails test` vert (cliquet SimpleCov respecté) et `NO_COVERAGE=1 bin/rails test:system` (ou `bin/rails test:all`) vert.
- [ ] `bin/rubocop` 0 offense, `bin/brakeman` vert, `bin/bundler-audit` vert (hooks overcommit — jamais `--no-verify`).
- [ ] Aucune nouvelle gem, aucun `package.json`/`node_modules`, aucune URL externe dans le HTML.
- [ ] Branche/worktree via Herdr : `herdr worktree create --workspace w1 --branch feat/COM-<n>-landing-integration --label COM-<n>` ; PR vers `main` (jamais de push direct sur `main`) ; ticket passé `in_review` à Inès pour revue critique ; merge par Théo après verdict APPROUVE + CI verte.
- [ ] Après déploiement staging : `/` s'ouvre sans Basic et reste `noindex` ; une demande de démo de test apparaît en base ; `/admin`, `/kitchen`, `/display` demandent toujours le Basic ; compte rendu dans le ticket (sans identifiants).
- [ ] Commit(s) signés du coauthor Paperclip, message clair.
