# frozen_string_literal: true

require "test_helper"
require "rubocop"
require "yaml"
require_relative "../../../../../lib/rubocop/cop/bipcarte/rate_limit_policy"

class RateLimitPolicyCopTest < ActiveSupport::TestCase
  def offenses_in(source, path: "app/controllers/orders_controller.rb")
    config = RuboCop::Config.new({ "Bipcarte/RateLimitPolicy" => { "Enabled" => true, "Severity" => "error" } })
    cop = RuboCop::Cop::Bipcarte::RateLimitPolicy.new(config)
    processed_source = RuboCop::ProcessedSource.new(source, RUBY_VERSION.to_f, path)
    RuboCop::Cop::Commissioner.new([ cop ]).investigate(processed_source).offenses
  end

  test "signale la macro rate_limit Rails hors du registre" do
    source = <<~RUBY
      class Admin::SessionsController < ApplicationController
        rate_limit to: 10, within: 3.minutes, only: :create,
          with: -> { render :rate_limited, status: :too_many_requests }
      end
    RUBY

    offenses = offenses_in(source)

    assert_equal 1, offenses.size
    assert_equal RuboCop::Cop::Bipcarte::RateLimitPolicy::MSG, offenses.first.message
    assert_equal 2, offenses.first.line
  end

  test "signale une constante de seuil en dur hors du registre" do
    %w[RATE_LIMIT_MAX STAFF_RATE_LIMIT_MAX LOGIN_RATE_LIMIT_WINDOW].each do |constant|
      source = <<~RUBY
        class PlaceOrder
          #{constant} = 30
        end
      RUBY

      offenses = offenses_in(source, path: "app/services/place_order.rb")

      assert_equal 1, offenses.size, "#{constant} doit être signalée"
      assert_equal RuboCop::Cop::Bipcarte::RateLimitPolicy::MSG, offenses.first.message
      assert_equal 2, offenses.first.line
    end
  end

  test "accepte un alias constant qui référence le registre" do
    source = <<~RUBY
      class PlaceOrder
        RATE_LIMIT_WINDOW = RateLimit::Policies.fetch(:customer_order).within
        STAFF_RATE_LIMIT_MAX = RateLimit::Policies.fetch(:staff_order).to
      end
    RUBY

    assert_empty offenses_in(source, path: "app/services/place_order.rb")
  end

  test "accepte la définition du registre et les tests" do
    registry = <<~RUBY
      module RateLimit
        module Policies
          REGISTRY = { customer_order: Policy.new(name: :customer_order, to: 1, within: 5) }.freeze
        end
      end
    RUBY

    assert_empty offenses_in(registry, path: "app/services/rate_limit/policies.rb")

    test_source = "class FooTest\n  rate_limit to: 10, within: 3.minutes\nend\n"
    assert_empty offenses_in(test_source, path: "test/requests/foo_test.rb")
  end

  test "accepte une constante de seuil sans rapport avec le rate limiting" do
    source = <<~RUBY
      class PlaceOrder
        RATE_LIMIT_MESSAGE = "Veuillez patienter."
        MAX_IDEMPOTENCY_KEY_LENGTH = 128
      end
    RUBY

    assert_empty offenses_in(source, path: "app/services/place_order.rb")
  end

  test "le cop est requis, activé en severity error dans .rubocop.yml" do
    config_path = File.expand_path("../../../../../.rubocop.yml", __dir__)
    config = YAML.safe_load_file(config_path)
    cop_config = config["Bipcarte/RateLimitPolicy"]

    assert_includes config["require"], "./lib/rubocop/cop/bipcarte/rate_limit_policy"
    assert_equal true, cop_config["Enabled"]
    assert_equal "error", cop_config["Severity"]
    assert_includes cop_config["Include"], "app/**/*.rb"
  end
end
