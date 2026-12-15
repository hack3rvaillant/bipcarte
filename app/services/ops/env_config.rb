module Ops
  # Petites lectures de variables d'environnement numériques, tolérantes aux
  # valeurs absentes ou invalides (retour au défaut, jamais d'exception).
  module EnvConfig
    private
      def integer_env(name, default)
        raw = ENV[name].to_s.strip
        return default if raw.empty?

        parsed = Integer(raw, exception: false)
        parsed && parsed.positive? ? parsed : default
      end

      def float_env(name, default)
        raw = ENV[name].to_s.strip
        return default if raw.empty?

        parsed = Float(raw, exception: false)
        parsed && parsed.positive? ? parsed : default
      end
  end
end
