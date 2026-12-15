require "test_helper"

class I18nConfigurationTest < ActiveSupport::TestCase
  test "la langue de base est le français fr-FR" do
    assert_equal :"fr-FR", I18n.default_locale
  end

  test "fr-FR est la seule locale disponible pour le moment" do
    assert_equal [ :"fr-FR" ], I18n.available_locales
  end

  test "une locale non déclarée (en) est refusée" do
    assert_raises(I18n::InvalidLocale) do
      I18n.with_locale(:en) { I18n.t("hello") }
    end
  end

  test "les fichiers de config/locales ne déclarent que fr-FR" do
    root_locales = Rails.root.glob("config/locales/*.yml").flat_map { |file| YAML.load_file(file).keys }

    assert_equal [ "fr-FR" ], root_locales.uniq
  end

  test "les messages d'erreur Rails par défaut sont en français" do
    assert_equal "doit être rempli(e)", I18n.t("errors.messages.blank")
    assert_equal "doit être un nombre entier", I18n.t("errors.messages.not_an_integer")
    assert_equal "doit exister", I18n.t("errors.messages.required")
  end

  test "les formats de date et de nombre sont français" do
    assert_equal "15 décembre 2026", I18n.l(Date.new(2026, 12, 15), format: :long)
    assert_equal "15/12/2026", I18n.l(Date.new(2026, 12, 15))
    assert_equal ",", I18n.t("number.currency.format.separator")
    assert_equal "€", I18n.t("number.currency.format.unit")
  end

  test "les noms de modèles et d'attributs sont traduits en français" do
    assert_equal "Plat", MenuItem.model_name.human
    assert_equal "Nom", MenuItem.human_attribute_name(:name)
    assert_equal "Libellé", Table.human_attribute_name(:label)
  end

  test "les erreurs de validation sont rendues en français complet" do
    table = Table.new(label: "")

    assert_not table.valid?
    assert_includes table.errors.full_messages, "Libellé doit être rempli(e)"
  end

  test "les messages applicatifs sont servis depuis fr-FR" do
    assert_equal "Cuisine", I18n.t("bipcarte.helpers.station.cuisine")
  end

  test "une clé de traduction absente lève une erreur en test (cliquet)" do
    assert_raises(I18n::MissingTranslationData) do
      I18n.t("cle.absente")
    end
  end
end
