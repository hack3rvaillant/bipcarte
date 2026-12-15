require "test_helper"

class DemoRequestTest < ActiveSupport::TestCase
  def valid_attributes(overrides = {})
    {
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: "15 tables, une imprimante 80 mm.",
      consent: true
    }.merge(overrides)
  end

  test "valide avec les champs obligatoires et le consentement" do
    assert DemoRequest.new(valid_attributes).valid?
  end

  test "valide sans message (facultatif)" do
    assert DemoRequest.new(valid_attributes(message: "")).valid?
    assert DemoRequest.new(valid_attributes(message: nil)).valid?
  end

  test "refuse un nom de restaurant manquant avec le message exact" do
    record = DemoRequest.new(valid_attributes(restaurant_name: "  "))
    assert_not record.valid?
    assert_includes record.errors[:restaurant_name], "Indiquez le nom de votre restaurant."
  end

  test "refuse une ville manquante avec le message exact" do
    record = DemoRequest.new(valid_attributes(city: ""))
    assert_not record.valid?
    assert_includes record.errors[:city], "Indiquez votre ville."
  end

  test "refuse un contact manquant avec le message exact" do
    record = DemoRequest.new(valid_attributes(contact: " "))
    assert_not record.valid?
    assert_includes record.errors[:contact], "Indiquez un téléphone ou un e-mail pour que l'on vous recontacte."
  end

  test "refuse un consentement non coché avec le message exact" do
    record = DemoRequest.new(valid_attributes(consent: false))
    assert_not record.valid?
    assert_includes record.errors[:consent], "Merci de cocher la case pour que nous puissions vous recontacter."
  end

  test "refuse les longueurs maximales dépassées" do
    record = DemoRequest.new(valid_attributes(
      restaurant_name: "a" * 121,
      city: "b" * 121,
      contact: "06" + "1" * 159,
      message: "m" * 1001
    ))
    assert_not record.valid?
    assert_includes record.errors[:restaurant_name], "Le nom du restaurant dépasse 120 caractères."
    assert_includes record.errors[:city], "La ville dépasse 120 caractères."
    assert_includes record.errors[:contact],
      I18n.t("bipcarte.models.demo_request.contact_invalid")
    assert_includes record.errors[:message], "Votre message dépasse 1000 caractères."
  end

  test "accepte une longueur exactement à la limite" do
    record = DemoRequest.new(valid_attributes(
      restaurant_name: "a" * 120,
      city: "b" * 120,
      contact: "a" * 148 + "@example.com",
      message: "m" * 1000
    ))
    assert record.valid?, record.errors.full_messages.join(", ")
  end

  test "accepte un e-mail valide" do
    assert DemoRequest.new(valid_attributes(contact: "contact@monresto.fr")).valid?
  end

  test "accepte un téléphone français plausible" do
    assert DemoRequest.new(valid_attributes(contact: "06 12 34 56 78")).valid?
    assert DemoRequest.new(valid_attributes(contact: "+33 6 12 34 56 78")).valid?
    assert DemoRequest.new(valid_attributes(contact: "06.12.34.56.78")).valid?
  end

  test "refuse un contact invalide avec le message exact" do
    [
      "abc",
      "contact@",
      "06 12 34",
      "0612345678901234",
      "kebab 06 12 34 56 78"
    ].each do |invalid_contact|
      record = DemoRequest.new(valid_attributes(contact: invalid_contact))
      assert_not record.valid?, "#{invalid_contact.inspect} aurait dû être refusé"
      assert_includes record.errors[:contact],
        I18n.t("bipcarte.models.demo_request.contact_invalid")
    end
  end

  test "spam? est vrai si le honeypot est rempli" do
    record = DemoRequest.new(valid_attributes)
    assert_not record.spam?

    record.site_web = "https://spam.example"
    assert record.spam?
  end

  test "nettoie les espaces autour des champs" do
    record = DemoRequest.new(valid_attributes(
      restaurant_name: "  Kebab du Coin  ",
      city: "  Bordeaux  ",
      contact: "  06 12 34 56 78  ",
      message: "  Bonjour  "
    ))
    record.valid?
    assert_equal "Kebab du Coin", record.restaurant_name
    assert_equal "Bordeaux", record.city
    assert_equal "06 12 34 56 78", record.contact
    assert_equal "Bonjour", record.message
  end

  test "le honeypot n'est jamais persisté" do
    record = DemoRequest.new(valid_attributes.merge(site_web: "spam"))
    record.save!
    assert_nil record.reload.attributes["site_web"]
  end
end
