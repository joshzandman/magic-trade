class StampExistingUsersAsUsa < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE users SET country_code = 'US' WHERE country_code IS NULL OR country_code <> 'US'"
  end

  def down
    # Irreversible: we do not restore previous country codes.
  end
end
