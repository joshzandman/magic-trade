# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_08_19_200000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "conversations", force: :cascade do |t|
    t.datetime "buyer_archived_at"
    t.integer "buyer_id", null: false
    t.datetime "buyer_last_read_at"
    t.datetime "created_at", null: false
    t.datetime "last_message_at"
    t.integer "listing_id", null: false
    t.datetime "seller_archived_at"
    t.integer "seller_id", null: false
    t.datetime "seller_last_read_at"
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_conversations_on_buyer_id"
    t.index ["last_message_at"], name: "index_conversations_on_last_message_at"
    t.index ["listing_id", "buyer_id"], name: "index_conversations_on_listing_id_and_buyer_id", unique: true
    t.index ["listing_id"], name: "index_conversations_on_listing_id"
    t.index ["seller_id"], name: "index_conversations_on_seller_id"
  end

  create_table "follows", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "followed_id", null: false
    t.integer "follower_id", null: false
    t.datetime "updated_at", null: false
    t.index ["followed_id"], name: "index_follows_on_followed_id"
    t.index ["follower_id", "followed_id"], name: "index_follows_on_follower_id_and_followed_id", unique: true
    t.index ["follower_id"], name: "index_follows_on_follower_id"
  end

  create_table "listing_flags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "listing_id", null: false
    t.text "note", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["listing_id", "user_id"], name: "index_listing_flags_on_listing_id_and_user_id", unique: true
    t.index ["listing_id"], name: "index_listing_flags_on_listing_id"
    t.index ["user_id"], name: "index_listing_flags_on_user_id"
  end

  create_table "listing_views", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "listing_id", null: false
    t.string "visitor_key", null: false
    t.index ["listing_id", "visitor_key"], name: "index_listing_views_on_listing_id_and_visitor_key", unique: true
    t.index ["listing_id"], name: "index_listing_views_on_listing_id"
  end

  create_table "listings", force: :cascade do |t|
    t.string "category"
    t.string "condition", default: "good", null: false
    t.datetime "created_at", null: false
    t.string "created_by"
    t.string "currency", default: "USD", null: false
    t.string "demo_video_title"
    t.string "demo_video_url"
    t.text "description"
    t.boolean "featured", default: false, null: false
    t.boolean "free_shipping", default: false, null: false
    t.boolean "includes_instructions", default: true, null: false
    t.integer "offer_min_cents"
    t.boolean "offers_enabled", default: true, null: false
    t.json "photos_order", default: [], null: false
    t.integer "price_cents"
    t.string "product_url"
    t.datetime "published_at"
    t.boolean "rare", default: false, null: false
    t.integer "retail_price_cents"
    t.integer "shipping_ca_cents", default: 0, null: false
    t.integer "shipping_cents", default: 0, null: false
    t.integer "shipping_us_cents", default: 0, null: false
    t.string "slug"
    t.string "status", default: "draft", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.integer "views_count", default: 0, null: false
    t.index ["category"], name: "index_listings_on_category"
    t.index ["featured"], name: "index_listings_on_featured"
    t.index ["published_at"], name: "index_listings_on_published_at"
    t.index ["rare"], name: "index_listings_on_rare"
    t.index ["slug"], name: "index_listings_on_slug", unique: true
    t.index ["status"], name: "index_listings_on_status"
    t.index ["user_id"], name: "index_listings_on_user_id"
  end

  create_table "live_events", force: :cascade do |t|
    t.integer "actor_id"
    t.string "body"
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.index ["actor_id"], name: "index_live_events_on_actor_id"
    t.index ["created_at"], name: "index_live_events_on_created_at"
    t.index ["kind"], name: "index_live_events_on_kind"
  end

  create_table "messages", force: :cascade do |t|
    t.text "body", null: false
    t.integer "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "email_notified_at"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["user_id"], name: "index_messages_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.integer "actor_id"
    t.text "body"
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.bigint "notifiable_id"
    t.string "notifiable_type"
    t.datetime "read_at"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.integer "user_id", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable_type_and_notifiable_id"
    t.index ["user_id", "created_at"], name: "index_notifications_on_user_id_and_created_at"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "offers", force: :cascade do |t|
    t.datetime "accepted_at"
    t.integer "amount_cents", null: false
    t.integer "buyer_id", null: false
    t.datetime "created_at", null: false
    t.string "last_offered_by", default: "buyer", null: false
    t.integer "listing_id", null: false
    t.datetime "responded_at"
    t.integer "seller_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_offers_on_buyer_id"
    t.index ["listing_id", "buyer_id"], name: "index_offers_on_listing_id_and_buyer_id"
    t.index ["listing_id"], name: "index_offers_on_listing_id"
    t.index ["seller_id"], name: "index_offers_on_seller_id"
    t.index ["status"], name: "index_offers_on_status"
  end

  create_table "orders", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.integer "buyer_id", null: false
    t.text "buyer_notes"
    t.datetime "created_at", null: false
    t.string "currency", default: "USD", null: false
    t.integer "listing_id", null: false
    t.integer "offer_id"
    t.datetime "paid_at"
    t.string "paypal_capture_id"
    t.string "paypal_order_id"
    t.datetime "review_requested_at"
    t.integer "seller_id", null: false
    t.string "ship_to_city"
    t.string "ship_to_country"
    t.string "ship_to_email"
    t.string "ship_to_line1"
    t.string "ship_to_line2"
    t.string "ship_to_name"
    t.string "ship_to_postal_code"
    t.string "ship_to_state"
    t.datetime "shipped_at"
    t.integer "shipping_cents", default: 0, null: false
    t.text "shipping_notes"
    t.string "status", default: "open", null: false
    t.datetime "tos_accepted_at"
    t.string "tracking_number"
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_orders_on_buyer_id"
    t.index ["listing_id"], name: "index_orders_on_listing_id"
    t.index ["offer_id"], name: "index_orders_on_offer_id"
    t.index ["paypal_order_id"], name: "index_orders_on_paypal_order_id", unique: true
    t.index ["seller_id"], name: "index_orders_on_seller_id"
    t.index ["status"], name: "index_orders_on_status"
  end

  create_table "presences", force: :cascade do |t|
    t.string "city"
    t.string "country_code"
    t.datetime "created_at", null: false
    t.string "guest_token"
    t.json "journey", default: [], null: false
    t.string "path"
    t.string "region"
    t.datetime "seen_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["guest_token"], name: "index_presences_on_guest_token", unique: true
    t.index ["seen_at"], name: "index_presences_on_seen_at"
    t.index ["user_id"], name: "index_presences_on_user_id", unique: true
  end

  create_table "ratings", force: :cascade do |t|
    t.integer "buyer_id", null: false
    t.datetime "created_at", null: false
    t.integer "listing_id", null: false
    t.integer "order_id", null: false
    t.integer "score", null: false
    t.integer "seller_id", null: false
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_ratings_on_buyer_id"
    t.index ["listing_id"], name: "index_ratings_on_listing_id"
    t.index ["order_id"], name: "index_ratings_on_order_id", unique: true
    t.index ["seller_id"], name: "index_ratings_on_seller_id"
  end

  create_table "saved_searches", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_notified_at"
    t.string "query", null: false
    t.string "query_key", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["user_id", "query_key"], name: "index_saved_searches_on_user_id_and_query_key", unique: true
    t.index ["user_id"], name: "index_saved_searches_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.integer "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", limit: 1024, null: false
    t.integer "channel_hash", limit: 8, null: false
    t.datetime "created_at", null: false
    t.binary "payload", limit: 536870912, null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", limit: 4, null: false
    t.datetime "created_at", null: false
    t.binary "key", limit: 1024, null: false
    t.integer "key_hash", limit: 8, null: false
    t.binary "value", limit: 536870912, null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "support_messages", force: :cascade do |t|
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.integer "support_thread_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["support_thread_id", "created_at"], name: "index_support_messages_on_support_thread_id_and_created_at"
    t.index ["support_thread_id"], name: "index_support_messages_on_support_thread_id"
    t.index ["user_id"], name: "index_support_messages_on_user_id"
  end

  create_table "support_threads", force: :cascade do |t|
    t.datetime "admin_last_read_at"
    t.datetime "created_at", null: false
    t.datetime "last_message_at"
    t.datetime "resolved_at"
    t.integer "resolved_by_id"
    t.string "status", default: "open", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.datetime "user_last_read_at"
    t.index ["last_message_at"], name: "index_support_threads_on_last_message_at"
    t.index ["resolved_by_id"], name: "index_support_threads_on_resolved_by_id"
    t.index ["status"], name: "index_support_threads_on_status"
    t.index ["user_id"], name: "index_support_threads_on_user_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.datetime "banned_at"
    t.integer "completed_sales_count", default: 0, null: false
    t.string "country_code"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email_address", null: false
    t.string "first_name"
    t.string "last_name"
    t.string "name"
    t.string "password_digest", null: false
    t.string "paypal_email"
    t.string "public_name"
    t.string "removed_email"
    t.string "role", default: "member", null: false
    t.string "ship_to_city"
    t.string "ship_to_email"
    t.string "ship_to_line1"
    t.string "ship_to_line2"
    t.string "ship_to_name"
    t.string "ship_to_postal_code"
    t.string "ship_to_state"
    t.datetime "tos_accepted_at"
    t.json "unsplash_banner"
    t.datetime "unsplash_banner_refreshed_at"
    t.datetime "updated_at", null: false
    t.string "username", null: false
    t.index ["banned_at"], name: "index_users_on_banned_at"
    t.index ["country_code"], name: "index_users_on_country_code"
    t.index ["deleted_at"], name: "index_users_on_deleted_at"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  create_table "visits", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.date "visited_on", null: false
    t.string "visitor_key", null: false
    t.index ["user_id"], name: "index_visits_on_user_id"
    t.index ["visited_on"], name: "index_visits_on_visited_on"
    t.index ["visitor_key", "visited_on"], name: "index_visits_on_visitor_key_and_visited_on", unique: true
  end

  create_table "wishlist_items", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "listing_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["listing_id"], name: "index_wishlist_items_on_listing_id"
    t.index ["user_id", "listing_id"], name: "index_wishlist_items_on_user_id_and_listing_id", unique: true
    t.index ["user_id"], name: "index_wishlist_items_on_user_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "conversations", "listings"
  add_foreign_key "conversations", "users", column: "buyer_id"
  add_foreign_key "conversations", "users", column: "seller_id"
  add_foreign_key "follows", "users", column: "followed_id"
  add_foreign_key "follows", "users", column: "follower_id"
  add_foreign_key "listing_flags", "listings"
  add_foreign_key "listing_flags", "users"
  add_foreign_key "listing_views", "listings"
  add_foreign_key "listings", "users"
  add_foreign_key "live_events", "users", column: "actor_id"
  add_foreign_key "messages", "conversations"
  add_foreign_key "messages", "users"
  add_foreign_key "notifications", "users"
  add_foreign_key "notifications", "users", column: "actor_id"
  add_foreign_key "offers", "listings"
  add_foreign_key "offers", "users", column: "buyer_id"
  add_foreign_key "offers", "users", column: "seller_id"
  add_foreign_key "orders", "listings"
  add_foreign_key "orders", "offers"
  add_foreign_key "orders", "users", column: "buyer_id"
  add_foreign_key "orders", "users", column: "seller_id"
  add_foreign_key "presences", "users"
  add_foreign_key "ratings", "listings"
  add_foreign_key "ratings", "orders"
  add_foreign_key "ratings", "users", column: "buyer_id"
  add_foreign_key "ratings", "users", column: "seller_id"
  add_foreign_key "saved_searches", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "support_messages", "support_threads"
  add_foreign_key "support_messages", "users"
  add_foreign_key "support_threads", "users"
  add_foreign_key "support_threads", "users", column: "resolved_by_id"
  add_foreign_key "visits", "users"
  add_foreign_key "wishlist_items", "listings"
  add_foreign_key "wishlist_items", "users"
end
