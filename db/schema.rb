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

ActiveRecord::Schema[8.1].define(version: 2026_12_16_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.bigint "restaurant_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id", "position"], name: "index_categories_on_restaurant_id_and_position"
    t.index ["restaurant_id"], name: "index_categories_on_restaurant_id"
  end

  create_table "demo_requests", force: :cascade do |t|
    t.string "restaurant_name", null: false
    t.string "city", null: false
    t.string "contact", null: false
    t.text "message"
    t.boolean "consent", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_demo_requests_on_created_at"
  end

  create_table "menu_imports", force: :cascade do |t|
    t.bigint "restaurant_id", null: false
    t.string "status", default: "pending", null: false
    t.jsonb "draft", default: {}, null: false
    t.integer "attempts", default: 0, null: false
    t.string "error_code"
    t.string "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id", "created_at"], name: "index_menu_imports_on_restaurant_id_and_created_at"
    t.index ["restaurant_id"], name: "index_menu_imports_on_restaurant_id"
  end

  create_table "menu_items", force: :cascade do |t|
    t.bigint "restaurant_id", null: false
    t.bigint "category_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "price_cents", null: false
    t.string "photo_url"
    t.boolean "available", default: true, null: false
    t.integer "kcal"
    t.jsonb "labels", default: [], null: false
    t.jsonb "allergens", default: [], null: false
    t.string "station", default: "cuisine", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id", "position"], name: "index_menu_items_on_category_id_and_position"
    t.index ["category_id"], name: "index_menu_items_on_category_id"
    t.index ["restaurant_id", "available"], name: "index_menu_items_on_restaurant_id_and_available"
    t.index ["restaurant_id"], name: "index_menu_items_on_restaurant_id"
  end

  create_table "option_groups", force: :cascade do |t|
    t.bigint "menu_item_id", null: false
    t.string "name", null: false
    t.boolean "required", default: false, null: false
    t.integer "min_sel", default: 0, null: false
    t.integer "max_sel", default: 1, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["menu_item_id"], name: "index_option_groups_on_menu_item_id"
  end

  create_table "options", force: :cascade do |t|
    t.bigint "group_id", null: false
    t.string "name", null: false
    t.integer "price_delta_cents", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_options_on_group_id"
  end

  create_table "order_events", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "from_status"
    t.string "to_status", null: false
    t.string "actor"
    t.datetime "created_at", null: false
    t.index ["order_id", "created_at"], name: "index_order_events_on_order_id_and_created_at"
    t.index ["order_id"], name: "index_order_events_on_order_id"
  end

  create_table "order_items", force: :cascade do |t|
    t.bigint "round_id", null: false
    t.bigint "menu_item_id", null: false
    t.string "name_snapshot", null: false
    t.integer "unit_price_cents", null: false
    t.integer "qty", default: 1, null: false
    t.text "note"
    t.string "station", default: "cuisine", null: false
    t.jsonb "options_snapshot", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["menu_item_id"], name: "index_order_items_on_menu_item_id"
    t.index ["round_id"], name: "index_order_items_on_round_id"
  end

  create_table "order_rounds", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.integer "round_number", default: 1, null: false
    t.datetime "created_at", null: false
    t.string "idempotency_key"
    t.index ["order_id", "idempotency_key"], name: "index_order_rounds_on_order_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["order_id", "round_number"], name: "index_order_rounds_on_order_id_and_round_number", unique: true
    t.index ["order_id"], name: "index_order_rounds_on_order_id"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "restaurant_id", null: false
    t.bigint "table_id", null: false
    t.integer "ticket_number", null: false
    t.date "ticket_date", null: false
    t.string "status", default: "received", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "idempotency_key"
    t.index ["restaurant_id", "created_at"], name: "index_orders_on_restaurant_id_and_created_at", order: { created_at: :desc }
    t.index ["restaurant_id", "status"], name: "index_orders_on_restaurant_id_and_status"
    t.index ["restaurant_id", "ticket_date", "ticket_number"], name: "index_orders_on_restaurant_date_ticket", unique: true
    t.index ["restaurant_id"], name: "index_orders_on_restaurant_id"
    t.index ["table_id", "idempotency_key"], name: "index_orders_on_table_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["table_id"], name: "index_orders_on_table_id"
  end

  create_table "restaurants", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "logo_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "trial_ends_at"
    t.string "service_mode", default: "comptoir", null: false
    t.index ["slug"], name: "index_restaurants_on_slug", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tables", force: :cascade do |t|
    t.bigint "restaurant_id", null: false
    t.string "label", null: false
    t.string "token", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id", "label"], name: "index_tables_on_restaurant_id_and_label", unique: true
    t.index ["restaurant_id"], name: "index_tables_on_restaurant_id"
    t.index ["token"], name: "index_tables_on_token", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "restaurant_id"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["restaurant_id"], name: "index_users_on_restaurant_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "categories", "restaurants"
  add_foreign_key "menu_imports", "restaurants"
  add_foreign_key "menu_items", "categories"
  add_foreign_key "menu_items", "restaurants"
  add_foreign_key "option_groups", "menu_items"
  add_foreign_key "options", "option_groups", column: "group_id"
  add_foreign_key "order_events", "orders"
  add_foreign_key "order_items", "menu_items"
  add_foreign_key "order_items", "order_rounds", column: "round_id"
  add_foreign_key "order_rounds", "orders"
  add_foreign_key "orders", "restaurants"
  add_foreign_key "orders", "tables"
  add_foreign_key "sessions", "users"
  add_foreign_key "tables", "restaurants"
  add_foreign_key "users", "restaurants"
end
