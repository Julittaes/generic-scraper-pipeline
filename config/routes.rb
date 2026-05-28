Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :candidates, only: [:index]
  end

  root "dashboard#index"
  post "dashboard/fetch_candidates",   to: "dashboard#fetch_candidates",   as: :fetch_candidates_dashboard
  post "dashboard/refetch_candidates", to: "dashboard#refetch_candidates", as: :refetch_candidates_dashboard
  get  "dashboard/export_candidates",  to: "dashboard#export_candidates",  as: :export_candidates_dashboard
end
