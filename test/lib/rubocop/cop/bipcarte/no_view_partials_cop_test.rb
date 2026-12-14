# frozen_string_literal: true

require "test_helper"
require "rubocop"
require "yaml"
require_relative "../../../../../lib/bipcarte/no_view_partials_linter"
require_relative "../../../../../lib/rubocop/cop/bipcarte/no_view_partials"

class NoViewPartialsCopTest < ActiveSupport::TestCase
  def offenses_in(source, path: "app/helpers/orders_helper.rb")
    config = RuboCop::Config.new({ "Bipcarte/NoViewPartials" => { "Enabled" => true, "Severity" => "error" } })
    cop = RuboCop::Cop::Bipcarte::NoViewPartials.new(config)
    processed_source = RuboCop::ProcessedSource.new(source, RUBY_VERSION.to_f, path)
    RuboCop::Cop::Commissioner.new([ cop ]).investigate(processed_source).offenses
  end

  test "signale render en chaîne, render partial:, render collection: et render @collection dans un helper" do
    source = <<~RUBY
      module OrdersHelper
        def order_row(order)
          render "orders/row", order: order
          render partial: "orders/card", locals: { order: order }
          render collection: @orders, as: :order
          render @orders
        end
      end
    RUBY

    offenses = offenses_in(source)

    assert_equal 4, offenses.size
    assert(offenses.all? { |o| o.message == Bipcarte::NoViewPartialsLinter::MESSAGE })
    assert_equal [ 3, 4, 5, 6 ], offenses.map(&:line)
  end

  test "accepte render de composant, render d'une instance, yield et un commentaire" do
    source = <<~RUBY
      module OrdersHelper
        def order_row(order)
          # render "orders/commentee"
          render Ui::OrderRowComponent.new(order: order)
          render component_instance
          yield
        end
      end
    RUBY

    assert_empty offenses_in(source)
  end

  test "en contrôleur, accepte render de template, render :new, render layout:, render json: et signale les partials" do
    source = <<~RUBY
      class OrdersController < ApplicationController
        def index
          render "home/index", status: :unprocessable_entity
          render :new
          render layout: "ticket"
          render json: { ok: true }
          render partial: "orders/list"
          render @orders
        end
      end
    RUBY

    offenses = offenses_in(source, path: "app/controllers/orders_controller.rb")

    assert_equal [ 7, 8 ], offenses.map(&:line)
  end

  test "le cop est activé en severity error dans .rubocop.yml" do
    config = YAML.safe_load_file(File.expand_path("../../../../../.rubocop.yml", __dir__))
    cop_config = config["Bipcarte/NoViewPartials"]

    assert_equal true, cop_config["Enabled"]
    assert_equal "error", cop_config["Severity"]
  end
end
