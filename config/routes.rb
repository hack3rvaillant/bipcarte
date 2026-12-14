Rails.application.routes.draw do
  # Health check for load balancers and uptime monitors
  get "up" => "rails/health#show", as: :rails_health_check

  # PWA manifest / service worker served as ERB, without any Node build
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

  # Landing Bipcarte
  root "home#index"

  # Pages légales publiques (COM-35) — services par l'app Rails, sans JS ni tracker
  get "mentions-legales", to: "legal#mentions_legales", as: :mentions_legales
  get "cgv", to: "legal#cgv", as: :cgv
  get "cgu", to: "legal#cgu", as: :cgu
  get "politique-confidentialite", to: "legal#politique_confidentialite", as: :politique_confidentialite
  get "cookies", to: "legal#cookies", as: :cookies

  # Carte client (scan QR de table) : /r/:slug/t/:token
  get "r/:slug/t/:token", to: "customer/menus#show", as: :customer_menu

  # Suivi de commande client : /r/:slug/o/:order_id
  get "r/:slug/o/:order_id", to: "customer/orders#show", as: :customer_order

  # Écran cuisine (KDS)
  get "kitchen", to: "kitchen#index", as: :kitchen

  # Écran d'appel des commandes prêtes
  get "display", to: "display#index", as: :display

  # Back-office restaurateur (protégé par session gérant, sauf /admin/login)
  namespace :admin do
    root "dashboard#index"
    get "login", to: "sessions#new", as: :login
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy", as: :logout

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
