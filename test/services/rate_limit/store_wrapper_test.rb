require "test_helper"

class RateLimitStoreWrapperTest < ActiveSupport::TestCase
  class FakeStore
    attr_reader :calls

    def initialize(result: nil, raise_error: nil)
      @result = result
      @raise_error = raise_error
      @calls = []
    end

    def increment(key, amount, expires_in:)
      @calls << [ key, amount, expires_in ]
      raise @raise_error if @raise_error

      @result
    end
  end

  test "increment délègue au store et retourne le compteur" do
    store = FakeStore.new(result: 3)
    wrapper = RateLimit::StoreWrapper.new(store: store)

    assert_equal 3, wrapper.increment("cle", expires_in: 3.minutes)
    assert_equal [ [ "cle", 1, 3.minutes ] ], store.calls
    assert_nil wrapper.last_error
  end

  test "increment retourne nil quand le store renvoie nil (Solid Cache Failsafe)" do
    wrapper = RateLimit::StoreWrapper.new(store: FakeStore.new(result: nil))

    assert_nil wrapper.increment("cle", expires_in: 3.minutes)
    assert_nil wrapper.last_error
  end

  test "increment rattrape toute exception du store, retourne nil et conserve la classe d'erreur" do
    wrapper = RateLimit::StoreWrapper.new(store: FakeStore.new(raise_error: ActiveRecord::StatementTimeout.new("timeout")))

    assert_nil wrapper.increment("cle", expires_in: 3.minutes)
    assert_equal ActiveRecord::StatementTimeout, wrapper.last_error.class
  end

  test "read et write rattrapent aussi les indisponibilités du store" do
    failing = Class.new do
      def read(*) = raise("panne")
      def write(*) = raise("panne")
    end.new
    wrapper = RateLimit::StoreWrapper.new(store: failing)

    assert_nil wrapper.read("cle")
    assert_equal false, wrapper.write("cle", 1.0, expires_in: 1.minute)
  end

  test "read et write délèguent au store nominal" do
    memory = ActiveSupport::Cache::MemoryStore.new
    wrapper = RateLimit::StoreWrapper.new(store: memory)

    assert_equal true, wrapper.write("cle", 42.0, expires_in: 1.minute)
    assert_equal 42.0, wrapper.read("cle")
    assert_nil wrapper.read("absente")
  end
end
