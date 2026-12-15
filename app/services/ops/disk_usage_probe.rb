require "open3"

module Ops
  # Sonde d'occupation disque (COM-42) : `df -P <montage>` et lecture de la
  # capacité (5e colonne, ex. « 86% »). Le runner est injectable pour les tests
  # (aucune dépendance au disque réel).
  class DiskUsageProbe
    DEFAULT_RUNNER = ->(path) { Open3.capture3("df", "-P", path.to_s) }

    def initialize(runner: DEFAULT_RUNNER)
      @runner = runner
    end

    # Retourne le pourcentage utilisé (Integer) ou nil si la sonde échoue.
    def usage(path)
      stdout, _stderr, status = @runner.call(path.to_s)
      return nil unless status.success?

      parse_df(stdout)
    rescue StandardError => error
      Rails.logger.warn("DiskUsageProbe: sonde indisponible (#{error.class.name})")
      nil
    end

    private
      def parse_df(output)
        line = output.to_s.lines.map(&:strip).reject(&:empty?).last
        return nil if line.nil?

        match = /\A(\d+)%\z/.match(line.split[4].to_s)
        match ? match[1].to_i : nil
      end
  end
end
