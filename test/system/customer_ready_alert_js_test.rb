require "application_system_test_case"

# Parcours suivi client avec JavaScript (Stimulus) pour l'alerte « commande prête » (F19) :
# - bannière plein écran injectée comme le ferait un Turbo Stream (rendu réel du composant) ;
# - son + vibration uniquement après un premier geste utilisateur (politique autoplay) ;
# - le geste amorce réellement l'audio (play() muet) pour débloquer les navigateurs stricts ;
# - état par commande ET par tour : un nouveau tour (F07) rejoue bannière et sonnerie ;
# - bouton « J'ai compris » pour masquer la bannière, dégradation silencieuse si refusé.
#
# Les tests Selenium tournent sur un serveur Puma séparé : les données créées doivent
# être commitées (pas de transaction de test englobante) pour être visibles du serveur.
class CustomerReadyAlertJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  self.use_transactional_tests = false

  def setup_fixtures; end
  def teardown_fixtures; end

  setup do
    @slug = "js-ready-#{SecureRandom.hex(4)}"
    @restaurant = Restaurant.create!(name: "JS Ready", slug: @slug)
    @table = @restaurant.tables.create!(label: "Table 7", token: "js-ready-token-#{SecureRandom.hex(6)}")
    @order = @restaurant.orders.create!(table: @table)
  end

  teardown do
    Restaurant.find_by(slug: @slug)&.destroy!
  end

  test "la bannière prête reste en attente puis déclenche son et vibration au déverrouillage" do
    visit tracking_path
    assert_selector "main[data-controller~='ready-alert']"
    install_media_spies

    inject_ready_broadcast

    assert_selector "[data-ready-banner]"
    assert_selector "main[data-ready-alert-pending='true']"
    assert_no_selector "main[data-ready-alert-rung='true']"

    # La bannière plein écran couvre la page : le premier geste sur la bannière déverrouille l'audio.
    find(".ready-banner-number").click

    assert_selector "main[data-ready-alert-unlocked='true']"
    assert_selector "main[data-ready-alert-rung='true']"
    assert_selector "main[data-ready-alert-pending='false']"
    # Le geste déclenche directement la sonnerie réelle (pas d'amorçage séparé).
    assert_equal 1, page.evaluate_script("window.__playCalls")
    assert_equal [ [ 200, 100, 200 ] ], page.evaluate_script("window.__vibrations")
  end

  test "le bouton Activer les alertes amorce play() dans le geste puis J'ai compris masque la bannière" do
    visit tracking_path
    install_media_spies
    click_button "Activer les alertes"
    assert_selector "main[data-ready-alert-unlocked='true']"
    # Le déverrouillage doit appeler play() pendant le geste utilisateur (autoplay iOS Safari).
    assert_equal 1, page.evaluate_script("window.__playCalls")

    inject_ready_broadcast

    assert_selector "main[data-ready-alert-rung='true']"
    # La sonnerie réelle ajoute un second appel play().
    assert_equal 2, page.evaluate_script("window.__playCalls")

    click_button "J'ai compris"

    assert_selector "[data-ready-banner]", visible: false
    assert_selector ".order-status", text: "Prête"
  end

  test "commande déjà prête au chargement : son en attente puis pas de nouvelle sonnerie après rechargement" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    visit tracking_path
    install_media_spies

    assert_selector "[data-ready-banner]"
    assert_selector "main[data-ready-alert-pending='true']"

    find(".ready-banner-number").click
    assert_selector "main[data-ready-alert-rung='true']"
    assert_equal 1, page.evaluate_script("window.__playCalls")

    # Rechargement (repli polling) : la bannière reste visible mais la sonnerie ne rejoue pas.
    visit tracking_path
    install_media_spies
    assert_selector "[data-ready-banner]"
    assert_no_selector "main[data-ready-alert-rung='true']"

    find(".ready-banner-number").click
    assert_no_selector "main[data-ready-alert-rung='true']"
    # Seul l'amorçage audio du geste a lieu, aucune sonnerie.
    assert_equal 1, page.evaluate_script("window.__playCalls")
  end

  test "alerte perdue au tour suivant (F07) : le tour 2 rejoue la bannière et la sonnerie" do
    @order.order_rounds.create!
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    visit tracking_path
    install_media_spies
    assert_selector "[data-ready-banner]", visible: true
    assert_selector "[data-ready-alert-round='1']"

    click_button "J'ai compris"
    assert_selector "[data-ready-banner]", visible: false

    # Nouveau tour : la commande repasse Reçue puis Prête, avec un round 2.
    @order.order_rounds.create!
    @order.reopen_for_new_round!
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    execute_script "window.__playCalls = 0; window.__vibrations = []"
    inject_status_broadcast

    assert_selector "[data-ready-alert-round='2']"
    assert_selector "[data-ready-banner]", visible: true
    assert_selector "main[data-ready-alert-rung='true']"
    assert_equal 1, page.evaluate_script("window.__playCalls")
    assert_equal [ [ 200, 100, 200 ] ], page.evaluate_script("window.__vibrations")

    # Après rechargement, la bannière du tour 2 reste visible (le dismiss du tour 1 ne s'applique pas).
    visit tracking_path
    assert_selector "[data-ready-alert-round='2']"
    assert_selector "[data-ready-banner]", visible: true
  end

  test "audio refusé ou vibration indisponible : dégradation silencieuse, bannière visible" do
    visit tracking_path
    execute_script <<~JS
      window.__playCalls = 0
      window.__playRejected = false
      HTMLMediaElement.prototype.play = function() {
        window.__playCalls += 1;
        window.__playRejected = true;
        return Promise.reject(new Error("NotAllowedError"));
      };
      try {
        Object.defineProperty(navigator, "vibrate", {
          value: () => { throw new Error("refusé"); },
          configurable: true
        });
      } catch (error) {}
    JS

    inject_ready_broadcast
    find(".ready-banner-number").click

    assert_selector "main[data-ready-alert-rung='true']"
    assert_selector "[data-ready-banner]", visible: true
    assert_selector ".ready-banner-title", text: /prête/
    assert_equal 1, page.evaluate_script("window.__playCalls")
    assert page.evaluate_script("window.__playRejected")
  end

  private
    def tracking_path
      "/r/#{@slug}/o/#{@order.id}"
    end

    def install_media_spies
      execute_script <<~JS
        window.__playCalls = 0
        window.__vibrations = []
        HTMLMediaElement.prototype.play = function() {
          window.__playCalls += 1;
          return Promise.resolve();
        };
        Object.defineProperty(navigator, "vibrate", {
          value: (pattern) => { window.__vibrations.push(pattern); return true; },
          configurable: true
        });
      JS
    end

    # Simule le Turbo Stream de OrderBroadcast : passe la commande Prête puis remplace
    # le contenu de #order_status_<id> par le rendu réel du composant serveur.
    def inject_ready_broadcast
      @order.transition_to!("preparing", actor: "staff") unless @order.reload.status == "ready"
      @order.transition_to!("ready", actor: "staff") unless @order.status == "ready"
      inject_status_broadcast
    end

    def inject_status_broadcast
      html = ApplicationController.render(
        inline: "<%= render Customer::OrderStatusComponent.new(order: order) %>",
        locals: { order: @order.reload },
        layout: false
      )
      execute_script "document.getElementById('order_status_#{@order.id}').innerHTML = arguments[0]", html
    end
end
