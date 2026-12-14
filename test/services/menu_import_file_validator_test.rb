require "test_helper"

class MenuImportFileValidatorTest < ActiveSupport::TestCase
  def upload(path, content_type:, filename: File.basename(path))
    Rack::Test::UploadedFile.new(path, content_type, original_filename: filename)
  end

  def from_content(name, content)
    dir = Dir.mktmpdir
    path = File.join(dir, name)
    File.binwrite(path, content)
    yield path
  ensure
    FileUtils.remove_entry(dir) if dir
  end

  def pdf_with_pages(count)
    pages = (1..count).map { |i| "#{i} 0 obj << /Type /Page >> endobj\n" }.join
    "%PDF-1.4\n#{pages}%%EOF\n"
  end

  test "accepte un JPEG, un .jpeg et un PDF valides" do
    assert MenuImportFileValidator.validate!(upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.jpg"))
    assert MenuImportFileValidator.validate!(upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.jpeg"))
    assert MenuImportFileValidator.validate!(upload(file_fixture("plat.pdf"), content_type: "application/pdf", filename: "carte.pdf"))
  end

  test "accepte une signature PDF précédée d'un court en-tête binaire" do
    from_content("carte.pdf", "\x00\x01entete\n%PDF-1.4\n1 0 obj << /Type /Page >> endobj\n%%EOF\n") do |path|
      assert MenuImportFileValidator.validate!(upload(path, content_type: "application/pdf", filename: "carte.pdf"))
    end
  end

  test "refuse un fichier vide" do
    from_content("vide.jpg", "") do |path|
      error = assert_raises(MenuImportFileValidator::InvalidFile) do
        MenuImportFileValidator.validate!(upload(path, content_type: "image/jpeg", filename: "vide.jpg"))
      end
      assert_match(/vide/, error.message)
    end
  end

  test "refuse une extension incohérente avec le type MIME" do
    error = assert_raises(MenuImportFileValidator::InvalidFile) do
      MenuImportFileValidator.validate!(upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.png"))
    end
    assert_match(/Format non pris en charge/, error.message)
  end

  test "accepte un PDF de 5 pages et refuse un PDF de 6 pages" do
    from_content("cinq.pdf", pdf_with_pages(5)) do |path|
      assert MenuImportFileValidator.validate!(upload(path, content_type: "application/pdf", filename: "cinq.pdf"))
    end

    from_content("six.pdf", pdf_with_pages(6)) do |path|
      error = assert_raises(MenuImportFileValidator::InvalidFile) do
        MenuImportFileValidator.validate!(upload(path, content_type: "application/pdf", filename: "six.pdf"))
      end
      assert_match(/6 pages/, error.message)
      assert_match(/5 maximum/, error.message)
    end
  end
end
