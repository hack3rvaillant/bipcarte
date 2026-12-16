Rails.application.routes.draw do
  # Health check for load balancers and uptime monitors
  get "up" => "rails/health#show", as: :rails_health_check

  # PWA manifest / service worker served as ERB, without any Node build
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

  # Landing Bipcarte
  root "home#index"

  # Pages légales publiques (COM-35) — servies par l'app Rails, sans JS ni tracker
  get "mentions-legales", to: "legal#mentions_legales", as: :mentions_legales
  get "cgv", to: "legal#cgv", as: :cgv
  get "cgu", to: "legal#cgu", as: :cgu
  get "politique-confidentialite", to: "legal#politique_confidentialite", as: :politique_confidentialite
  get "cookies", to: "legal#cookies", as: :cookies

  # Formulaire de demande de démo (POST uniquement)
  resources :demo_requests, only: :create

  # Inscription self-service (COM-128) : gérant + restaurant, essai 14 jours
  get "inscription", to: "registrations#new", as: :inscription
  post "inscription", to: "registrations#create"

  # Carte client (scan QR de table) : /r/:slug/t/:token
  get "r/:slug/t/:token", to: "customer/menus#show", as: :customer_menu

  # Style guide vivant du design system (dev/staging ; protégé en production)
  get "styleguide", to: "styleguide#index", as: :styleguide

  # Disponibilité des plats pour le retrait à chaud (F28) — polling client ≤ 5 s
  get "r/:slug/t/:token/menu_availability", to: "customer/menus#menu_availability", as: :customer_menu_availability

  # Envoi d'une commande depuis le panier local (F06, COM-22)
  post "r/:slug/t/:token/orders", to: "customer/orders#create", as: :customer_table_orders

  # Écran de confirmation plein écran (numéro en très grand), puis suivi (F06/F10)
  get "r/:slug/o/:order_id/confirmation", to: "customer/orders#confirmation", as: :customer_order_confirmation

  # Suivi de commande client : /r/:slug/o/:order_id
  get "r/:slug/o/:order_id", to: "customer/orders#show", as: :customer_order

  # Ajout d'un tour à une commande existante (F07, COM-24) — scopé par le token
  # de table (secret du QR) pour que seule la table propriétaire puisse écrire.
  post "r/:slug/t/:token/o/:order_id/rounds", to: "customer/order_rounds#create", as: :customer_order_rounds

  # Écran cuisine (KDS)
  get "kitchen", to: "kitchen#index", as: :kitchen

  # KDS : transitions de statut (F27) et tickets imprimables par poste (F23)
  namespace :kitchen do
    patch "orders/:id/transition", to: "order_transitions#update", as: :order_transition
    get "tickets/:order_round_id", to: "tickets#show", as: :ticket
  end

  # Prise de commande par le personnel (F26) : protégée par la session gérant (/admin/login)
  get "staff", to: "staff/orders#new", as: :staff
  post "staff/orders", to: "staff/orders#create", as: :staff_orders
  get "staff/orders/:id/confirmation", to: "staff/orders#confirmation", as: :staff_order_confirmation
  post "staff/cart_items", to: "staff/cart_items#create", as: :staff_cart_items
  patch "staff/cart_items/:id/increment", to: "staff/cart_items#increment", as: :increment_staff_cart_item
  patch "staff/cart_items/:id/decrement", to: "staff/cart_items#decrement", as: :decrement_staff_cart_item
  delete "staff/cart_items/:id", to: "staff/cart_items#destroy", as: :staff_cart_item

  # Écran d'appel des commandes prêtes
  get "display", to: "display#index", as: :display

  # Back-office restaurateur (protégé par session gérant, sauf /admin/login)
  namespace :admin do
    root "dashboard#index"
    get "login", to: "sessions#new", as: :login
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy", as: :logout

    # Onboarding du nouveau gérant (COM-128) — déclaré avant le catch_all
    get "onboarding", to: "onboarding#index", as: :onboarding

    # Compte gérant : suppression self-service (COM-130), scopée Current.restaurant
    get "account", to: "accounts#show", as: :account
    delete "account", to: "accounts#destroy"

    # Mode de service de l'établissement (COM-152) : bascule comptoir / service à table
    patch "service_mode", to: "service_modes#update", as: :service_mode

    # Jeu de données de démo en 1 clic (T2 / COM-129) — scopé à Current.restaurant
    post "demo_data", to: "demo_data#create", as: :demo_data

    # Page « Tester » du tunnel démo (T3 / COM-131) — QR des tables + accès cuisine 2e écran
    get "tester", to: "tester#index", as: :tester

    resources :tables, only: %i[ index new create edit update destroy ] do
      collection { get :print }
    end

    # Éditeur de carte (F30) : /admin/menu + CRUD catégories et plats
    get "menu", to: "menus#show", as: :menu

    # Import de carte photo/PDF → brouillon (F31) : /admin/menu/imports
    resources :menu_imports, path: "menu/imports", only: %i[new create show update] do
      member do
        post :publish
        post :abandon
      end
    end
    resources :categories, only: %i[new create edit update destroy] do
      member do
        patch :move_up
        patch :move_down
      end
    end
    resources :menu_items, only: %i[new create edit update destroy] do
      member do
        patch :toggle_available
        patch :move_up
        patch :move_down
        delete :photo, action: :destroy_photo
      end
    end

    # Options de carte (COM-11) : /admin/menu/menu_items/:menu_item_id/option_groups
    resources :menu_items, path: "menu/menu_items", only: [] do
      resources :option_groups, only: %i[index new create edit update destroy] do
        member do
          patch :move_up
          patch :move_down
        end

        resources :options, only: %i[new create edit update destroy] do
          member do
            patch :move_up
            patch :move_down
          end
        end
      end
    end

    get "*path", to: "dashboard#index", as: :catch_all
  end
end
