# Génère le QR code d'une table en SVG inline (F32).
# 100 % local via rqrcode : aucune API externe, aucune dépendance JS.
class TableQrCode
  LEVEL = :m
  MODULE_SIZE = 4

  attr_reader :url

  def initialize(url)
    @url = url
  end

  # Fragment <svg> complet (sans prologue XML) à intégrer tel quel dans la vue ERB.
  # rqrcode n'écrit que des coordonnées de modules : aucune donnée utilisateur n'est
  # recopiée dans le markup.
  def svg
    qr = RQRCode::QRCode.new(url, level: LEVEL)
    dimension = qr.qrcode.module_count * MODULE_SIZE
    body = qr.as_svg(
      standalone: false,
      use_path: true,
      fill: "ffffff",
      module_size: MODULE_SIZE,
      offset: 0
    )

    %(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{dimension} #{dimension}" ) +
      %(class="qr-svg" shape-rendering="crispEdges" role="img" aria-label="QR code de la table">) +
      "#{body}</svg>"
  end
end
