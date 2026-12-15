# frozen_string_literal: true

require "test_helper"
require "rubocop"
require "yaml"
require_relative "../../../../../lib/rubocop/cop/bipcarte/state_machine_aasm"

class StateMachineAasmCopTest < ActiveSupport::TestCase
  def offenses_in(source, path: "app/models/order.rb")
    config = RuboCop::Config.new({ "Bipcarte/StateMachineAasm" => { "Enabled" => true, "Severity" => "error" } })
    cop = RuboCop::Cop::Bipcarte::StateMachineAasm.new(config)
    processed_source = RuboCop::ProcessedSource.new(source, RUBY_VERSION.to_f, path)
    RuboCop::Cop::Commissioner.new([ cop ]).investigate(processed_source).offenses
  end

  test "signale un modèle avec validates inclusion + STATUSES sans AASM" do
    source = <<~RUBY
      class MenuImport < ApplicationRecord
        STATUSES = %w[pending processing draft].freeze
        validates :status, inclusion: { in: STATUSES }
      end
    RUBY

    offenses = offenses_in(source, path: "app/models/menu_import.rb")

    assert_equal 1, offenses.size
    assert_equal RuboCop::Cop::Bipcarte::StateMachineAasm::MSG, offenses.first.message
    assert_equal 1, offenses.first.line
  end

  test "signale une constante *_TRANSITIONS et une méthode transition_to! sans AASM" do
    source = <<~RUBY
      class Order < ApplicationRecord
        VALID_TRANSITIONS = { "received" => %w[preparing] }.freeze

        def transition_to!(new_status)
          update!(status: new_status)
        end
      end
    RUBY

    offenses = offenses_in(source)

    assert_equal 1, offenses.size
    assert_equal 1, offenses.first.line
  end

  test "signale un enum Rails sur status ou state sans AASM" do
    %w[status state].each do |attribute|
      source = <<~RUBY
        class Payment < ApplicationRecord
          enum :#{attribute}, { pending: 0, paid: 1, failed: 2 }
        end
      RUBY

      offenses = offenses_in(source, path: "app/models/payment.rb")

      assert_equal 1, offenses.size, "enum :#{attribute} doit être signalé"
    end
  end

  test "signale enum status: sous forme de hash" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        enum status: { pending: 0, paid: 1 }
      end
    RUBY

    assert_equal 1, offenses_in(source, path: "app/models/payment.rb").size
  end

  test "signale un enum sur un attribut suffixé *_status ou *_state sans AASM" do
    %w[payment_status delivery_state].each do |attribute|
      source = <<~RUBY
        class Payment < ApplicationRecord
          enum :#{attribute}, { pending: 0, paid: 1, failed: 2 }
        end
      RUBY

      offenses = offenses_in(source, path: "app/models/payment.rb")

      assert_equal 1, offenses.size, "enum :#{attribute} doit être signalé"
    end
  end

  test "signale une validation d'inclusion sur un attribut suffixé *_status ou *_state" do
    %w[payment_status delivery_state].each do |attribute|
      source = <<~RUBY
        class Payment < ApplicationRecord
          validates :#{attribute}, inclusion: { in: %w[pending paid] }
        end
      RUBY

      offenses = offenses_in(source, path: "app/models/payment.rb")

      assert_equal 1, offenses.size, "validates :#{attribute}, inclusion doit être signalé"
    end
  end

  test "signale des mises à jour répétées d'un attribut suffixé *_status vers plusieurs valeurs" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        def pay!
          update!(payment_status: "paid")
        end

        def fail!
          self.payment_status = "failed"
          save!
        end
      end
    RUBY

    assert_equal 1, offenses_in(source, path: "app/models/payment.rb").size
  end

  test "n'additionne pas des mises à jour portant sur deux attributs suffixés distincts" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        def pay!
          update!(payment_status: "paid")
        end

        def ship!
          update!(delivery_status: "shipped")
        end
      end
    RUBY

    assert_empty offenses_in(source, path: "app/models/payment.rb")
  end

  test "accepte un attribut suffixé *_status dès que AASM est inclus" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        include AASM

        enum :payment_status, { pending: 0, paid: 1 }
        validates :payment_status, inclusion: { in: %w[pending paid] }

        aasm column: :payment_status do
          state :pending, initial: true
          state :paid
        end
      end
    RUBY

    assert_empty offenses_in(source, path: "app/models/payment.rb")
  end

  test "signale des mises à jour répétées de status vers plusieurs valeurs" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        def pay!
          update!(status: "paid")
        end

        def fail!
          update!(status: "failed")
        end
      end
    RUBY

    assert_equal 1, offenses_in(source, path: "app/models/payment.rb").size
  end

  test "signale une validation d'inclusion sur state" do
    source = <<~RUBY
      class Shipment < ApplicationRecord
        validates :state, inclusion: { in: %w[draft sent] }
      end
    RUBY

    assert_equal 1, offenses_in(source, path: "app/models/shipment.rb").size
  end

  test "accepte un modèle avec include AASM et bloc aasm" do
    source = <<~RUBY
      class Order < ApplicationRecord
        include AASM

        STATUSES = %w[received preparing ready served].freeze
        validates :status, inclusion: { in: STATUSES }

        aasm column: :status do
          state :received, initial: true
          state :preparing

          event :start_preparing do
            transitions from: :received, to: :preparing
          end
        end
      end
    RUBY

    assert_empty offenses_in(source)
  end

  test "accepte un modèle sans colonne de statut de cycle de vie" do
    source = <<~RUBY
      class Restaurant < ApplicationRecord
        validates :name, presence: true
        validates :slug, uniqueness: true
      end
    RUBY

    assert_empty offenses_in(source, path: "app/models/restaurant.rb")
  end

  test "accepte un enum sur un autre attribut que status ou state" do
    source = <<~RUBY
      class MenuItem < ApplicationRecord
        STATIONS = %w[cuisine bar].freeze
        enum :station, { cuisine: 0, bar: 1 }
        validates :name, presence: true
      end
    RUBY

    assert_empty offenses_in(source, path: "app/models/menu_item.rb")
  end

  test "accepte un enum sur status dès que AASM est inclus" do
    source = <<~RUBY
      class Payment < ApplicationRecord
        include AASM
        enum status: { pending: 0, paid: 1 }
      end
    RUBY

    assert_empty offenses_in(source, path: "app/models/payment.rb")
  end

  test "le cop est requis, activé en severity error sur app/models dans .rubocop.yml" do
    config_path = File.expand_path("../../../../../.rubocop.yml", __dir__)
    config = YAML.safe_load_file(config_path)
    cop_config = config["Bipcarte/StateMachineAasm"]

    assert_includes config["require"], "./lib/rubocop/cop/bipcarte/state_machine_aasm"
    assert_equal true, cop_config["Enabled"]
    assert_equal "error", cop_config["Severity"]
    assert_includes cop_config["Include"], "app/models/**/*.rb"
  end
end
