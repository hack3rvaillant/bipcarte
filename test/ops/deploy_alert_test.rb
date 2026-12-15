require "test_helper"
require "open3"
require "rbconfig"
require "socket"
require "json"

# Script de hook Kamal `bin/ops/deploy_alert` (COM-42) : ping healthchecks.io
# start/success/fail et alerte AlertNotifier en cas d'échec, sans jamais afficher
# l'URL de ping ni le webhook (secrets). Testé contre un serveur HTTP local.
class DeployAlertTest < ActiveSupport::TestCase
  SCRIPT_PATH = Rails.root.join("bin/ops/deploy_alert").to_s

  class LocalHttpServer
    attr_reader :requests, :port

    def initialize(&responder)
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.addr[1]
      @responder = responder || ->(_method, _path, _body) { "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK" }
      @requests = []
      @mutex = Mutex.new
      @thread = Thread.new { serve }
    end

    def url(path = "/")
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

        headers = {}
        while (line = client.gets) && line != "\r\n"
          key, value = line.split(": ", 2)
          headers[key.downcase] = value.to_s.strip if key
        end
        body = client.read(headers["content-length"].to_i)
        method, path = request_line.split(" ")
        @mutex.synchronize { @requests << { method: method, path: path, body: body } }
        client.write(@responder.call(method, path, body))
      rescue Errno::EPIPE, Errno::ECONNRESET, IOError
        nil
      ensure
        client.close unless client.closed?
      end
  end

  setup do
    @requests = []
    @server = LocalHttpServer.new { |method, path, body| @requests << { method: method, path: path, body: body }; "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK" }
  end

  teardown do
    @server.close
  end

  def run_script(*args, env: {})
    Open3.capture3(env, RbConfig.ruby, SCRIPT_PATH, *args)
  end

  test "start : ping /start sur l'URL healthchecks.io sans afficher le token" do
    out, err, status = run_script("start", env: { "OPS_DEPLOY_PING_URL" => @server.url("/ping/token-secret-uuid") })

    assert status.success?, "stderr: #{err}"
    assert_equal [ [ "GET", "/ping/token-secret-uuid/start" ] ], @server.requests.map { |r| [ r[:method], r[:path] ] }
    refute_includes out + err, "token-secret-uuid"
  end

  test "success : ping l'URL de succès (sans suffixe)" do
    out, err, status = run_script("success", env: { "OPS_DEPLOY_PING_URL" => @server.url("/ping/token-secret-uuid") })

    assert status.success?, "stderr: #{err}"
    assert_equal [ "/ping/token-secret-uuid" ], @server.requests.map { |r| r[:path] }
    refute_includes out + err, "token-secret-uuid"
  end

  test "fail : ping /fail et envoie une alerte JSON au webhook, sans secret affiché" do
    env = {
      "OPS_DEPLOY_PING_URL" => @server.url("/ping/token-secret-uuid"),
      "OPS_ALERT_WEBHOOK_URL" => @server.url("/alert/secret-hook-path"),
      "OPS_DEPLOY_ENV" => "staging"
    }

    out, err, status = run_script("fail", env: env)

    assert status.success?, "stderr: #{err}"
    paths = @server.requests.map { |r| r[:path] }
    assert_includes paths, "/ping/token-secret-uuid/fail"
    alert_request = @server.requests.find { |r| r[:path] == "/alert/secret-hook-path" }
    assert alert_request, "aucune alerte POST envoyée : #{paths.inspect}"
    assert_equal "POST", alert_request[:method]
    text = JSON.parse(alert_request[:body])["text"]
    assert_includes text, "[CRITICAL]"
    assert_includes text, "échec"
    assert_includes text, "env=staging"
    assert_includes text, "source=deploy_alert"
    refute_includes out + err, "token-secret-uuid"
    refute_includes out + err, "secret-hook-path"
  end

  test "sans variables d'environnement : no-op silencieux, exit 0" do
    env = { "OPS_DEPLOY_PING_URL" => nil, "OPS_ALERT_WEBHOOK_URL" => nil, "OPS_DEPLOY_ENV" => nil }
    out, _err, status = run_script("success", env: env)

    assert status.success?
    assert_empty @server.requests
    assert_includes out, "aucun canal"
  end

  test "run : commande réussie ⇒ ping start puis success, exit 0" do
    env = { "OPS_DEPLOY_PING_URL" => @server.url("/ping/token-secret-uuid"), "OPS_ALERT_WEBHOOK_URL" => nil }
    out, err, status = run_script("run", "--", "/bin/sh", "-c", "exit 0", env: env)

    assert status.success?, "stderr: #{err}"
    assert_equal [ "/ping/token-secret-uuid/start", "/ping/token-secret-uuid" ], @server.requests.map { |r| r[:path] }
    refute_includes out + err, "token-secret-uuid"
  end

  test "run : commande en échec ⇒ ping fail, alerte, code de sortie propagé" do
    env = {
      "OPS_DEPLOY_PING_URL" => @server.url("/ping/token-secret-uuid"),
      "OPS_ALERT_WEBHOOK_URL" => @server.url("/alert/secret-hook-path"),
      "OPS_DEPLOY_ENV" => "production"
    }
    out, err, status = run_script("run", "--", "/bin/sh", "-c", "exit 3", env: env)

    assert_equal 3, status.exitstatus
    paths = @server.requests.map { |r| r[:path] }
    assert_includes paths, "/ping/token-secret-uuid/start"
    assert_includes paths, "/ping/token-secret-uuid/fail"
    alert_request = @server.requests.find { |r| r[:path] == "/alert/secret-hook-path" }
    assert alert_request, "aucune alerte POST envoyée"
    text = JSON.parse(alert_request[:body])["text"]
    assert_includes text, "code=3"
    assert_includes text, "env=production"
    refute_includes out + err, "token-secret-uuid"
    refute_includes out + err, "secret-hook-path"
  end

  test "mode inconnu : exit 2 avec message d'usage sur stderr" do
    _out, err, status = run_script("boum", env: {})

    assert_equal 2, status.exitstatus
    assert_includes err, "usage"
  end

  test "ping injoignable : exit 0 sans lever ni afficher l'URL" do
    env = { "OPS_DEPLOY_PING_URL" => "http://127.0.0.1:1/ping/token-secret-uuid", "OPS_ALERT_WEBHOOK_URL" => nil }
    out, err, status = run_script("success", env: env)

    assert status.success?
    refute_includes out + err, "token-secret-uuid"
  end
end
