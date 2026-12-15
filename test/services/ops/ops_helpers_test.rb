require "test_helper"

# Helpers internes des jobs d'alerting (COM-42) : lecture d'env numérique
# tolérante et verrou consultatif PostgreSQL.
class OpsHelpersTest < ActiveSupport::TestCase
  class EnvReader
    include Ops::EnvConfig

    public :integer_env, :float_env
  end

  class Locker
    include Ops::AdvisoryLock

    public :unlock
  end

  setup do
    @saved = ENV.to_h.slice("OPS_TEST_INT", "OPS_TEST_FLOAT")
  end

  teardown do
    @saved.each { |key, value| ENV[key] = value }
    %w[OPS_TEST_INT OPS_TEST_FLOAT].each { |key| ENV.delete(key) unless @saved.key?(key) }
  end

  test "integer_env : valeur absente, vide, invalide ou non positive ⇒ défaut" do
    reader = EnvReader.new

    assert_equal 7, reader.integer_env("OPS_TEST_INT", 7)

    ENV["OPS_TEST_INT"] = "abc"
    assert_equal 7, reader.integer_env("OPS_TEST_INT", 7)

    ENV["OPS_TEST_INT"] = "0"
    assert_equal 7, reader.integer_env("OPS_TEST_INT", 7)

    ENV["OPS_TEST_INT"] = "12"
    assert_equal 12, reader.integer_env("OPS_TEST_INT", 7)
  end

  test "float_env : valeur absente, vide, invalide ou non positive ⇒ défaut" do
    reader = EnvReader.new

    assert_equal 2.5, reader.float_env("OPS_TEST_FLOAT", 2.5)

    ENV["OPS_TEST_FLOAT"] = ""
    assert_equal 2.5, reader.float_env("OPS_TEST_FLOAT", 2.5)

    ENV["OPS_TEST_FLOAT"] = "abc"
    assert_equal 2.5, reader.float_env("OPS_TEST_FLOAT", 2.5)

    ENV["OPS_TEST_FLOAT"] = "-1"
    assert_equal 2.5, reader.float_env("OPS_TEST_FLOAT", 2.5)

    ENV["OPS_TEST_FLOAT"] = "5.5"
    assert_equal 5.5, reader.float_env("OPS_TEST_FLOAT", 2.5)
  end

  test "unlock : un échec de libération est loggé sans lever" do
    connection = Object.new
    def connection.uncached
      yield
    end

    def connection.select_value(*)
      raise ActiveRecord::StatementInvalid, "connexion perdue"
    end

    assert_nothing_raised { Locker.new.unlock(connection, 123) }
  end
end
