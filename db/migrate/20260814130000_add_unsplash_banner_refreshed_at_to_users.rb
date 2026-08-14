class AddUnsplashBannerRefreshedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :unsplash_banner_refreshed_at, :datetime
  end
end
