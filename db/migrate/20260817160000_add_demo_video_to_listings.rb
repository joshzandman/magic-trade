class AddDemoVideoToListings < ActiveRecord::Migration[8.1]
  def change
    add_column :listings, :demo_video_url, :string
    add_column :listings, :demo_video_title, :string
  end
end
