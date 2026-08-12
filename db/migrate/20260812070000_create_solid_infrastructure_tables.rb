# Loads Solid Queue / Cache / Cable tables onto the primary production database.
# (Rails 8 defaults use separate DBs; PaaS providers give one DATABASE_URL.)
class CreateSolidInfrastructureTables < ActiveRecord::Migration[8.1]
  def up
    load_schema "db/queue_schema.rb" unless table_exists?(:solid_queue_jobs)
    load_schema "db/cache_schema.rb" unless table_exists?(:solid_cache_entries)
    load_schema "db/cable_schema.rb" unless table_exists?(:solid_cable_messages)
  end

  def down
    drop_table :solid_cable_messages, if_exists: true
    drop_table :solid_cache_entries, if_exists: true

    %w[
      solid_queue_ready_executions
      solid_queue_claimed_executions
      solid_queue_blocked_executions
      solid_queue_failed_executions
      solid_queue_scheduled_executions
      solid_queue_recurring_executions
      solid_queue_semaphores
      solid_queue_pauses
      solid_queue_processes
      solid_queue_jobs
      solid_queue_recurring_tasks
    ].each { |name| drop_table name.to_sym, if_exists: true }
  end

  private

  def load_schema(relative_path)
    # Schema files use create_table(..., force: :cascade) which is safe on empty tables.
    load Rails.root.join(relative_path)
  end
end
