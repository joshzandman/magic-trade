class AddUnsplashBannerToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :unsplash_banner, :json
  end
end
