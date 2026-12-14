require "capybara/selenium/driver_specializations/chrome_driver"
require "selenium-webdriver"

# Réglages Chrome headless pour les tests système JS (driven_by :selenium, using: :headless_chrome).
#
# 1) Résolution du chromedriver : Selenium Manager privilégie un chromedriver trouvé dans le
#    PATH, même obsolète (ex. Homebrew v133 face à Chrome 159 → « session not created »).
#    On résout donc le driver avec Selenium Manager en masquant le chromedriver du PATH le
#    temps de la résolution ; Selenium télécharge/utilise le driver de la bonne version.
begin
  original_path = ENV["PATH"]
  path_without_chromedriver = original_path.to_s.split(File::PATH_SEPARATOR).reject do |dir|
    File.executable?(File.join(dir, "chromedriver"))
  end.join(File::PATH_SEPARATOR)

  ENV["PATH"] = path_without_chromedriver
  resolved = Selenium::WebDriver::DriverFinder.new(
    Selenium::WebDriver::Chrome::Options.new,
    Selenium::WebDriver::Chrome::Service.new
  ).driver_path
  Selenium::WebDriver::Chrome::Service.driver_path = resolved if resolved
rescue StandardError
  # Pas de driver résolu ici (hors ligne…) : on laisse Selenium Manager décider au lancement.
  nil
ensure
  ENV["PATH"] = original_path
end

# 2) Contournement d'incompatibilité Capybara 3.40 / Chrome récent (constaté avec Chrome 159) :
#    ChromeDriver#reset! envoie CDP `Storage.clearDataForOrigin` avec `origin: "*"`, que Chrome
#    refuse désormais (« invalid argument: * is not a valid URL »), ce qui fait échouer le
#    teardown de chaque test système JS. On remplace reset! par : vidage du stockage de
#    l'origine courante (dont sessionStorage du panier), navigation vers about:blank, cookies.
#    À retirer quand Capybara sera à jour.
module BipcarteChromeResetFix
  def reset!
    begin
      execute_script("window.sessionStorage.clear(); window.localStorage.clear();")
    rescue Selenium::WebDriver::Error::WebDriverError
      # Page sur une origine opaque (about:blank) : rien à nettoyer.
    end

    @browser.navigate.to("about:blank")
    delete_all_cookies
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(BipcarteChromeResetFix)
