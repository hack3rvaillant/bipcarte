require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Journal fichier optionnel (COM-42, docs/ops/alerting.md) : STDOUT reste la
  # sortie principale (driver Docker json-file, COM-41) ; si
  # OPS_RAILS_LOG_TO_FILE=true, dupliquer aussi vers OPS_RAILS_LOG_PATH (défaut
  # log/production.log) pour que Http5xxSpikeAlertJob parse la fenêtre glissante.
  if ENV["OPS_RAILS_LOG_TO_FILE"] == "true"
    log_path = ENV["OPS_RAILS_LOG_PATH"].to_s.strip.presence || Rails.root.join("log/#{Rails.env}.log").to_s
    file_logger = ActiveSupport::TaggedLogging.logger(File.open(log_path, "a"))
    file_logger.level = ActiveSupport::Logger.const_get(config.log_level.to_s.upcase)
    config.logger = ActiveSupport::BroadcastLogger.new(config.logger, file_logger)
  end

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  config.action_mailer.default_url_options = { host: "example.com" }

  # Envoi email applicatif (docs/ops/demo_mailbox.md, COM-121) : Hostinger Mail
  # API prioritaire quand la clé ET la boîte sont fournies (env.secret /
  # env.clear Kamal, aucun secret commité) ; sinon repli SMTP par variables
  # d'environnement ; sinon comportement par défaut de l'environnement.
  if ENV["HOSTINGER_EMAIL_API_KEY"].present? && ENV["HOSTINGER_EMAIL_MAILBOX_ID"].present?
    # La clé et la boîte sont lues dans l'ENV par HostingerMailApiDelivery.
    config.action_mailer.delivery_method = :hostinger_mail_api
  elsif ENV["SMTP_ADDRESS"].present?
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = {
      address: ENV["SMTP_ADDRESS"],
      port: Integer(ENV["SMTP_PORT"].to_s.strip.presence || "587", exception: false) || 587,
      user_name: ENV["SMTP_USERNAME"].presence,
      password: ENV["SMTP_PASSWORD"].presence,
      authentication: :plain,
      enable_starttls_auto: true,
      # Timeouts courts : un SMTP lent ne doit pas bloquer la requête appelante
      # pendant les 30 s / 60 s par défaut de Net::SMTP (voir docs/ops/uptime.md).
      open_timeout: 5,
      read_timeout: 5
    }
  end

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
