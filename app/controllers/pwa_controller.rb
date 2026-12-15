# Manifest PWA et service worker : fichiers publics par nature (le navigateur
# les récupère sans session), mais soumis à la protection staging comme le reste
# de l'application (Basic Auth quand STAGING_PROTECTED=true) — COM-108.
class PwaController < ApplicationController
  allow_unauthenticated_access
  skip_forgery_protection

  def service_worker
    render template: "pwa/service-worker", layout: false
  end

  def manifest
    render template: "pwa/manifest", layout: false
  end
end
