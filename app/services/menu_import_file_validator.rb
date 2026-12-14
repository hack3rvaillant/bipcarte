# Valide le fichier uploadé pour l'import de carte (F31) : extension, type MIME
# déclaré, taille (10 Mo max), contenu réel (signature binaire du fichier) et
# nombre de pages d'un PDF (5 max, comptage des objets /Type /Page).
# Le HEIC n'est pas décodable côté serveur : message explicite, conversion
# demandée en JPEG/PNG ou PDF.
class MenuImportFileValidator
  class InvalidFile < StandardError; end

  MAX_BYTES = 10.megabytes
  MAX_PDF_PAGES = 5
  PDF_PAGE_OBJECT = /\/Type\s*\/Page(?![a-zA-Z])/n

  TYPES = {
    "image/jpeg" => { extensions: %w[.jpg .jpeg], magic: "\xFF\xD8\xFF".b },
    "image/png" => { extensions: %w[.png], magic: "\x89PNG\r\n\x1A\n".b },
    "application/pdf" => { extensions: %w[.pdf], magic: "%PDF-".b }
  }.freeze

  HEIC_TYPES = %w[image/heic image/heif].freeze
  HEIC_EXTENSIONS = %w[.heic .heif].freeze
  PDF_MAGIC_OFFSET = 1024

  def self.validate!(upload)
    new(upload).validate!
  end

  def initialize(upload)
    @upload = upload
  end

  def validate!
    raise InvalidFile, "Aucun fichier fourni." if @upload.blank?

    content_type = @upload.content_type.to_s.downcase
    filename = @upload.original_filename.to_s
    extension = File.extname(filename).downcase

    if HEIC_TYPES.include?(content_type) || HEIC_EXTENSIONS.include?(extension)
      raise InvalidFile, "Les photos HEIC ne sont pas prises en charge : convertissez-les en JPEG ou importez un PDF."
    end

    type = TYPES[content_type]
    if type.nil? || !type[:extensions].include?(extension)
      raise InvalidFile, "Format non pris en charge : importez une photo JPEG/PNG ou un PDF."
    end

    size = @upload.size.to_i
    raise InvalidFile, "Le fichier ne doit pas dépasser 10 Mo." if size > MAX_BYTES
    raise InvalidFile, "Le fichier est vide." if size.zero?

    raise InvalidFile, "Le contenu du fichier ne correspond pas à son type déclaré." unless magic_matches?(type)

    validate_pdf_pages! if type[:magic] == "%PDF-".b

    true
  end

  private

    # Un PDF de carte dépasse rarement 5 pages. Au-delà, on refuse avec un message
    # actionnable plutôt que d'envoyer un document entier à l'API vision. Le
    # comptage lit les dictionnaires /Type /Page non compressés : si le PDF utilise
    # des flux d'objets compressés (comptage nul), on laisse passer (le service
    # documente alors que toutes les pages sont interprétées par l'API).
    def validate_pdf_pages!
      pages = pdf_page_count
      return if pages.zero? || pages <= MAX_PDF_PAGES

      raise InvalidFile, "Le PDF contient #{pages} pages (#{MAX_PDF_PAGES} maximum) : " \
                         "découpez votre carte ou importez des photos JPEG/PNG."
    end

    def pdf_page_count
      tempfile = @upload.tempfile
      tempfile.rewind
      data = tempfile.read.to_s.b
      tempfile.rewind
      data.scan(PDF_PAGE_OBJECT).size
    end

    def magic_matches?(type)
      bytes = head_bytes
      if type[:magic] == "%PDF-".b
        # La signature PDF peut être précédée d'un court en-tête binaire.
        bytes.include?(type[:magic])
      else
        bytes.start_with?(type[:magic])
      end
    end

    def head_bytes
      tempfile = @upload.tempfile
      tempfile.rewind
      data = tempfile.read(PDF_MAGIC_OFFSET + 16).to_s.b
      tempfile.rewind
      data
    end
end
