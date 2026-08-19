Rails.application.routes.draw do
  resource :session
  resource :presence, only: :create
  resources :passwords, param: :token
  resource :registration, only: %i[new create]
  resource :profile, only: %i[show edit update destroy]
  get "my_listings", to: "my_listings#index", as: :my_listings

  resources :users, only: [] do
    resources :follows, only: %i[create]
  end
  resources :follows, only: :destroy
  get "users/:id", to: "users#show", constraints: { id: /\d+/ }, as: :legacy_user

  resources :listings do
    resources :orders, only: :create
    resources :wishlist_items, only: :create
    resources :photos, only: %i[create destroy], controller: "listing_photos"
    resources :conversations, only: %i[new create]
    resources :flags, only: :create, controller: "listing_flags"
    resources :offers, only: :create
  end

  resources :offers, only: %i[index show] do
    member do
      post :accept
      post :decline
      post :counter
      post :withdraw
      post :checkout
    end
  end

  resources :saved_searches, only: %i[index create destroy]

  resources :wishlist_items, only: %i[index destroy]
  resources :notifications, only: %i[index destroy] do
    collection do
      post :mark_all_read
      delete :destroy_all
    end
    member do
      post :mark_read
    end
  end

  resources :conversations, only: %i[index show] do
    collection do
      get :archived
    end
    member do
      post :archive
      post :unarchive
    end
    resources :messages, only: :create
  end

  resource :support, only: :show, controller: "support_threads" do
    post :read
  end
  resources :support_messages, only: :create

  get "checkout/complete", to: "checkouts#complete", as: :complete_checkout
  get "checkout/cancel", to: "checkouts#cancel", as: :cancel_checkout
  get "checkout/mock", to: "checkouts#mock", as: :mock_checkout

  get "purchases", to: "orders#index", as: :purchases
  get "sold", to: "orders#sold", as: :sold
  post "sold/request_reviews", to: "orders#request_reviews", as: :request_reviews_sold

  resources :orders, only: :show do
    member do
      get :capture
      get :mock_paypal
      get :contact
      post :ship
      post :refund
      post :relist
    end
    resource :rating, only: :create
  end

  namespace :webhooks do
    post "paypal", to: "paypal#create"
  end

  namespace :admin do
    root to: "dashboard#show"
    resources :listings, only: [] do
      member do
        post :approve
        post :reject
        post :categorize
        post :feature
        post :unfeature
        post :rare
        post :unrare
      end
    end
    resources :users, only: %i[index show] do
      member do
        post :ban
        post :unban
        post :impersonate
      end
    end
    resource :impersonation, only: :destroy
    get "live", to: "live#show", as: :live
    resources :support_threads, only: %i[index show] do
      member do
        post :resolve
      end
      resources :messages, only: :create, controller: "support_messages"
    end
  end

  get "terms", to: "pages#terms"
  get "privacy", to: "pages#privacy"
  get "how-it-works", to: "pages#how_it_works", as: :how_it_works
  get "robots.txt", to: "pages#robots", defaults: { format: :text }, as: :robots
  get "sitemap.xml", to: "sitemaps#show", defaults: { format: :xml }, as: :sitemap

  get "search", to: "searches#index", as: :search
  get "search/suggest", to: "searches#suggest", as: :search_suggest

  get "up" => "rails/health#show", as: :rails_health_check

  root "pages#home"

  get "/:username/followers", to: "followers#index", as: :user_followers, constraints: { username: User::USERNAME_ROUTE }
  get "/:username", to: "users#show", as: :user, constraints: { username: User::USERNAME_ROUTE }
end
