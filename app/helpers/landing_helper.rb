module LandingHelper
  PRODUCTION_HOST = "https://bipcarte.fr"

  def staging_protected?
    ENV["STAGING_PROTECTED"] == "true"
  end

  def landing_indexable?
    !staging_protected?
  end

  def landing_canonical_url(path = request.path)
    "#{PRODUCTION_HOST}#{path == "/" ? "/" : path}"
  end

  def landing_contact_email
    ENV["LANDING_CONTACT_EMAIL"].presence || "[EMAIL_CONTACT]"
  end

  def landing_og_image_available?
    File.exist?(Rails.public_path.join("og-image.png"))
  end
end
