require "test_helper"
require "open3"
require "rbconfig"
require "socket"

# Sonde d'uptime externe (COM-38) : GET /up avec timeout, exit 0 si 200,
# exit non nul sinon, et ping healthchecks.io optionnel. Testée contre un
# serveur HTTP local sur 127.0.0.1 (aucun accès réseau externe).
class UptimeCheckTest < ActiveSupport::TestCase
  SCRIPT_PATH = Rails.root.join("bin/ops/uptime_check")

  class LocalHttpServer
    attr_reader :requests, :port

    def initialize(&responder)
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.addr[1]
      @responder = responder
      @requests = []
      @mutex = Mutex.new
      @thread = Thread.new { serve }
    end

    def url(path = "/up")
      "http://127.0.0.1:#{@port}#{path}"
    end

    def close
      @server.close unless @server.closed?
      @thread.join(1)
      @thread.kill
    end

    private
      def serve
        loop do
          client = @server.accept
          handle(client)
        end
      rescue IOError, Errno::EBADF
        nil
      end

      def handle(client)
        request_line = client.gets
        return unless request_line

        while (line = client.gets) && line != "\r\n"
          # saute les en-têtes
        end
        method, path = request_line.split(" ")
        @mutex.synchronize { @requests << [ method, path ] }
        response = @responder.call(method, path)
        client.write(response) if response
      rescue Errno::EPIPE, Errno::ECONNRESET, IOError
        nil
      ensure
        client.close unless client.closed?
      end
  end

  def http_response(status: 200, reason: "OK", body: "ok")
    "HTTP/1.1 #{status} #{reason}\r\nContent-Type: text/plain\r\n" \
      "Content-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}"
  end

  def with_server(responder, &block)
    server = LocalHttpServer.new(&responder)
    block.call(server)
  ensure
    server&.close
  end

  def run_check(env = {})
    base = { "UPTIME_URL" => nil, "UPTIME_TIMEOUT" => nil, "OPS_UPTIME_PING_URL" => nil }
    Open3.capture3(base.merge(env), RbConfig.ruby, SCRIPT_PATH.to_s)
  end

  test "script syntaxiquement valide et exécutable" do
    _out, err, status = Open3.capture3("ruby", "-c", SCRIPT_PATH.to_s)
    assert status.success?, "ruby -c a échoué : #{err}"
    assert File.executable?(SCRIPT_PATH), "bin/ops/uptime_check doit être exécutable (chmod +x)"
  end

  test "HTTP 200 sur /up ⇒ exit 0 et rapport OK" do
    with_server(->(_m, _p) { http_response }) do |server|
      out, err, status = run_check("UPTIME_URL" => server.url("/up"))

      assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
      assert_includes out, "OK"
      assert_equal [ [ "GET", "/up" ] ], server.requests
    end
  end

  test "HTTP 500 ⇒ exit non nul et rapport ECHEC" do
    with_server(->(_m, _p) { http_response(status: 500, reason: "Internal Server Error") }) do |server|
      out, err, status = run_check("UPTIME_URL" => server.url("/up"))

      assert_equal 1, status.exitstatus
      assert_includes err, "ECHEC"
      assert_includes err, "HTTP 500"
      assert_empty out
    end
  end

  test "redirection 302 (non-200) ⇒ exit non nul" do
    with_server(->(_m, _p) { http_response(status: 302, reason: "Found") }) do |server|
      _out, err, status = run_check("UPTIME_URL" => server.url("/up"))

      assert_equal 1, status.exitstatus
      assert_includes err, "HTTP 302"
    end
  end

  test "timeout de réponse ⇒ exit non nul dans le délai imparti" do
    slow = ->(_m, _p) { sleep 3; http_response }
    with_server(slow) do |server|
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      _out, err, status = run_check("UPTIME_URL" => server.url("/up"), "UPTIME_TIMEOUT" => "1")
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started

      assert_equal 1, status.exitstatus
      assert_includes err, "ECHEC"
      assert_includes err, "délai dépassé"
      assert_operator elapsed, :<, 3, "la sonde doit abandonner après UPTIME_TIMEOUT"
    end
  end

  test "connexion refusée ⇒ exit non nul" do
    probe = TCPServer.new("127.0.0.1", 0)
    port = probe.addr[1]
    probe.close

    _out, err, status = run_check("UPTIME_URL" => "http://127.0.0.1:#{port}/up", "UPTIME_TIMEOUT" => "2")

    assert_equal 1, status.exitstatus
    assert_includes err, "ECHEC"
  end

  test "UPTIME_TIMEOUT invalide (0, abc) ⇒ repli sur 10 s sans crash" do
    with_server(->(_m, _p) { http_response }) do |server|
      [ "0", "abc", "-3" ].each do |value|
        out, err, status = run_check("UPTIME_URL" => server.url("/up"), "UPTIME_TIMEOUT" => value)
        assert_equal 0, status.exitstatus, "UPTIME_TIMEOUT=#{value} : #{err}"
        assert_includes out, "OK"
      end
    end
  end

  test "aucune nouvelle tentative HTTP automatique (max_retries = 0)" do
    closed_once = false
    responder = lambda do |_m, _p|
      next http_response if closed_once

      closed_once = true
      nil # ferme la connexion sans réponse
    end
    with_server(responder) do |server|
      _out, err, status = run_check("UPTIME_URL" => server.url("/up"))

      assert_equal 1, status.exitstatus, "une seule requête attendue : #{err}"
      assert_equal [ [ "GET", "/up" ] ], server.requests
    end
  end

  test "URL invalide ⇒ exit 2 (erreur de configuration)" do
    _out, err, status = run_check("UPTIME_URL" => "pas-une-url")

    assert_equal 2, status.exitstatus
    assert_includes err, "UPTIME_URL invalide"
  end

  test "succès : ping healthchecks.io appelé, jamais affiché (token secret)" do
    responder = ->(_m, _p) { http_response }
    with_server(responder) do |server|
      out, err, status = run_check(
        "UPTIME_URL" => server.url("/up"),
        "OPS_UPTIME_PING_URL" => server.url("/ping/T0KEN-SECRET")
      )

      assert_equal 0, status.exitstatus, "stderr: #{err}"
      assert_equal [ [ "GET", "/up" ], [ "GET", "/ping/T0KEN-SECRET" ] ], server.requests
      refute_includes out + err, "T0KEN-SECRET"
    end
  end

  test "échec : ping healthchecks.io /fail appelé (pour éviter une fausse alerte morte)" do
    responder = ->(_m, path) do
      path == "/up" ? http_response(status: 500, reason: "Internal Server Error") : http_response
    end
    with_server(responder) do |server|
      _out, err, status = run_check(
        "UPTIME_URL" => server.url("/up"),
        "OPS_UPTIME_PING_URL" => server.url("/ping/T0KEN-SECRET")
      )

      assert_equal 1, status.exitstatus
      assert_equal [ [ "GET", "/up" ], [ "GET", "/ping/T0KEN-SECRET/fail" ] ], server.requests
      refute_includes err, "T0KEN-SECRET"
    end
  end

  test "ping healthchecks.io injoignable n'inverse pas le verdict de la sonde" do
    probe = TCPServer.new("127.0.0.1", 0)
    dead_port = probe.addr[1]
    probe.close

    with_server(->(_m, _p) { http_response }) do |server|
      out, err, status = run_check(
        "UPTIME_URL" => server.url("/up"),
        "OPS_UPTIME_PING_URL" => "http://127.0.0.1:#{dead_port}/ping/T0KEN-SECRET"
      )

      assert_equal 0, status.exitstatus
      assert_includes out, "OK"
      assert_includes err, "ping"
      refute_includes out + err, "T0KEN-SECRET"
    end
  end
end
