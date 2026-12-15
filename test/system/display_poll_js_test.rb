require "application_system_test_case"

# Repli polling de /display (F19) : si le WebSocket Turbo Streams n'est pas connecté,
# l'écran se recharge de lui-même toutes les ~4 s (≤ 5 s) ; connecté, il ne recharge pas.
class DisplayPollJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 800 ]

  test "sans WebSocket connecté /display se recharge en moins de 5 s" do
    visit "/display"

    assert_selector "main[data-controller='display-poll']"
    assert_selector "turbo-cable-stream-source", visible: false

    execute_script <<~JS
      window.__pollMarker = "alive";
      const source = document.querySelector("turbo-cable-stream-source");
      if (source) source.removeAttribute("connected");
    JS

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 8
    reloaded = false
    while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
      reloaded = page.evaluate_script("window.__pollMarker === undefined")
      break if reloaded

      sleep 0.25
    end

    assert reloaded, "l'écran /display doit se recharger quand le WebSocket n'est pas connecté"
  end

  test "avec WebSocket connecté /display ne se recharge pas au-delà de 5 s" do
    visit "/display"

    assert_selector "main[data-controller='display-poll']"
    execute_script <<~JS
      window.__pollMarker = "alive";
      const source = document.querySelector("turbo-cable-stream-source");
      if (source) source.setAttribute("connected", "");
    JS

    sleep 5.2
    assert_equal "alive", page.evaluate_script("window.__pollMarker")
  end
end
