# Résolution du mot de passe du compte gérant seedé par db/seeds.rb.
# - En dev/test : ADMIN_PASSWORD est optionnel, un défaut documenté dans le
#   README est accepté.
# - Hors dev/test (staging, production) : ADMIN_PASSWORD est obligatoire et ne
#   doit jamais être égal au défaut de développement (refus explicite : aucun
#   compte ne doit être créé avec un mot de passe public).
# - Dans tous les environnements, le mot de passe doit faire au moins 8 caractères.
class AdminSeedPassword
  ENV_KEY = "ADMIN_PASSWORD"
  DEVELOPMENT_DEFAULT = "bipcarte-dev-password"
  MIN_LENGTH = 8
  LOCAL_ENVIRONMENTS = %w[development test].freeze

  def self.resolve(env: ENV, environment: Rails.env)
    local = LOCAL_ENVIRONMENTS.include?(environment.to_s)
    configured = env[ENV_KEY].to_s

    if configured.blank? && !local
      raise "#{ENV_KEY} est obligatoire en dehors de development/test"
    end

    password = configured.blank? ? DEVELOPMENT_DEFAULT : configured

    if !local && password == DEVELOPMENT_DEFAULT
      raise "#{ENV_KEY} ne doit pas être le mot de passe par défaut de développement"
    end

    if password.length < MIN_LENGTH
      raise "#{ENV_KEY} doit contenir au moins #{MIN_LENGTH} caractères"
    end

    password
  end
end
