# frozen_string_literal: true

require "test_helper"
require "open3"
require "tmpdir"
require "yaml"
require_relative "../../../lib/bipcarte/no_view_partials_linter"

class NoViewPartialsLinterTest < ActiveSupport::TestCase
  TEST_ROOT = File.expand_path("../../..", __dir__)

  def setup
    @dir = Dir.mktmpdir("lint-views-test")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def write_view(relative_path, content)
    path = File.join(@dir, relative_path)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
    path
  end

  def lint(*paths)
    Bipcarte::NoViewPartialsLinter.new(root: @dir).lint_paths(paths)
  end

  def rubocop_config
    YAML.safe_load_file(File.join(TEST_ROOT, ".rubocop.yml"), permitted_classes: [], aliases: true)
  end

  # --- Cas acceptés ---

  test "accepte un ViewComponent rendu depuis une vue" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <h1>Bienvenue</h1>
      <%= render Ui::ButtonComponent.new(label: "Commander", href: "/r/bipcarte") %>
      <%= render SomeComponent.new %>
    ERB

    assert_empty lint(view)
  end

  test "accepte une instance de composant, yield et content_for" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render component_instance %>
      <%= yield %>
      <% content_for(:title) { "Accueil" } %>
    ERB

    assert_empty lint(view)
  end

  test "accepte un layout et un commentaire HTML citant un partial" do
    layout = write_view("app/views/layouts/application.html.erb", <<~ERB)
      <!DOCTYPE html>
      <!-- Exemple : <%= render "shared/ancien_partial" %> -->
      <body><%= yield %></body>
    ERB

    assert_empty lint(layout)
  end

  test "accepte un helper Ruby avec render de composant multiligne" do
    helper = write_view("app/helpers/orders_helper.rb", <<~RUBY)
      module OrdersHelper
        def order_row(order)
          render Ui::OrderRowComponent.new(
            order: order,
            compact: true
          )
        end
      end
    RUBY

    assert_empty lint(helper)
  end

  test "accepte les rendus de template et de layout dans un contrôleur" do
    controller = write_view("app/controllers/demo_requests_controller.rb", <<~RUBY)
      class DemoRequestsController < ApplicationController
        def create
          render "home/index", status: :unprocessable_entity
        end

        def show
          render :new
          render layout: "ticket"
          render json: { ok: true }
        end
      end
    RUBY

    assert_empty lint(controller)
  end

  # --- Cas refusés ---

  test "refuse render avec un chemin de partial en chaîne" do
    view = write_view("app/views/admin/orders/index.html.erb", <<~ERB)
      <h1>Commandes</h1>
      <%= render "orders/card", order: @order %>
    ERB

    offenses = lint(view)

    assert_equal 1, offenses.size
    offense = offenses.first
    assert_equal view, offense.path
    assert_equal 2, offense.line
    assert_includes offense.message, "Partial interdit"
    assert_includes offense.message, "ViewComponent"
    assert_includes offense.message, "Ui::<Nom>Component.new"
    assert_includes offense.message, "docs/architecture/vues-viewcomponents.md (COM-68)"
    assert_includes offense.message, "render_inline"
  end

  test "refuse render avec parenthèses et guillemets simples" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render('form', order: @order) %>
    ERB

    assert_equal 1, lint(view).size
  end

  test "refuse render sans balise <%= en début de ligne" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <% render "home/card" %>
    ERB

    assert_equal 1, lint(view).size
  end

  test "refuse render partial: sans locals" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render partial: "orders/card" %>
    ERB

    assert_equal 1, lint(view).size
  end

  test "refuse render partial: avec locals" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render partial: "orders/card", locals: { order: @order } %>
    ERB

    assert_equal 1, lint(view).size
  end

  test "refuse render collection: sans partial: et render d'une collection implicite" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render collection: @orders, as: :order %>
      <%= render partial: "orders/card", collection: @orders, as: :order %>
      <%= render @orders %>
    ERB

    assert_equal 3, lint(view).size
  end

  test "refuse render dans un mailer .text.erb" do
    mailer_view = write_view("app/views/user_mailer/welcome.text.erb", <<~ERB)
      Bonjour,
      <%= render "shared/signature" %>
    ERB

    assert_equal 1, lint(mailer_view).size
  end

  test "refuse render dans un helper Ruby et dans un composant ERB" do
    helper = write_view("app/helpers/orders_helper.rb", <<~RUBY)
      module OrdersHelper
        def order_row(order)
          # render "orders/commentee" ne compte pas
          render "orders/row", order: order
        end
      end
    RUBY
    component = write_view("app/components/ui/legacy_component.html.erb", <<~ERB)
      <%= render partial: "ui/old" %>
    ERB

    assert_equal 1, lint(helper).size
    assert_equal 1, lint(component).size
  end

  test "refuse un render multiligne dans un helper Ruby" do
    helper = write_view("app/helpers/orders_helper.rb", <<~RUBY)
      module OrdersHelper
        def order_row(order)
          render(
            "orders/row",
            order: order
          )
        end
      end
    RUBY

    offenses = lint(helper)

    assert_equal 1, offenses.size
    assert_equal 3, offenses.first.line
  end

  test "refuse render partial: et render @collection dans un contrôleur" do
    controller = write_view("app/controllers/orders_controller.rb", <<~RUBY)
      class OrdersController < ApplicationController
        def index
          render partial: "orders/list", locals: { orders: @orders }
          render @orders
        end
      end
    RUBY

    offenses = lint(controller)

    assert_equal 2, offenses.size
    assert(offenses.all? { |offense| offense.message == Bipcarte::NoViewPartialsLinter::MESSAGE })
  end

  # --- Exclusions legacy / config ---

  test "respecte les exclusions legacy" do
    view = write_view("app/views/admin/tables/new.html.erb", '<%= render "form", table: @table %>')
    linter = Bipcarte::NoViewPartialsLinter.new(root: @dir, excluded: [ "app/views/admin/tables/new.html.erb" ])

    assert_empty linter.lint_paths([ view ])
  end

  test "les exclusions de .rubocop.yml sont branchées sur le linter (lus depuis le YAML réel)" do
    excluded = Array(rubocop_config.dig("Bipcarte/NoViewPartials", "Exclude"))

    linter = Bipcarte::NoViewPartialsLinter.new(root: TEST_ROOT, excluded: excluded)
    if excluded.empty?
      assert_empty linter.lint_paths([ File.join(TEST_ROOT, "app/views/home/index.html.erb") ]),
        "liste legacy vide : aucune exclusion ne doit être appliquée"
    else
      legacy = excluded.first

      assert File.exist?(File.join(TEST_ROOT, legacy)), "exclusion legacy inexistante : #{legacy}"
      assert_empty linter.lint_paths([ legacy ]), "#{legacy} doit être exclu du lint"
    end
  end

  test "toute entrée Exclude legacy existe encore (liste strictement décroissante)" do
    excluded = Array(rubocop_config.dig("Bipcarte/NoViewPartials", "Exclude"))

    assert excluded.empty? || excluded.all? { |entry| File.exist?(File.join(TEST_ROOT, entry)) },
      "entrée Exclude obsolète (fichier converti ou supprimé ?) : #{excluded.reject { |e| File.exist?(File.join(TEST_ROOT, e)) }.join(', ')}. " \
      "La liste Exclude de Bipcarte/NoViewPartials ne doit que DÉCROÎTRE : retirez-la."
  end

  test ".rubocop.yml verrouille la règle Bipcarte/NoViewPartials en erreur bloquante" do
    cop = rubocop_config["Bipcarte/NoViewPartials"]

    assert_equal true, cop["Enabled"]
    assert_equal "error", cop["Severity"]
    include_patterns = Array(cop["Include"])
    assert_includes include_patterns, "app/views/**/*.erb"
    assert_includes include_patterns, "app/helpers/**/*.rb"
    assert_includes include_patterns, "app/controllers/**/*.rb"
  end

  test "bin/lint-views sort en erreur si un partial est introduit, et en succès sur main" do
    stdout, stderr, status = Open3.capture3(File.join(TEST_ROOT, "bin/lint-views"), chdir: TEST_ROOT)
    assert_empty stderr
    assert status.success?,
      "bin/lint-views doit être vert sur le dépôt : #{stdout}\n" \
      "(la branche est-elle à jour de origin/main ? un partial a-t-il été introduit ailleurs ?)"

    offending = File.join(@dir, "app/views/home/index.html.erb")
    FileUtils.mkdir_p(File.dirname(offending))
    File.write(offending, '<%= render "home/new_partial" %>')

    stdout, _stderr, status = Open3.capture3(File.join(TEST_ROOT, "bin/lint-views"), offending, chdir: TEST_ROOT)
    refute status.success?
    assert_includes stdout, "Bipcarte/NoViewPartials"
    assert_includes stdout, "Partial interdit"
  end

  test "bin/lint-views fonctionne depuis un autre répertoire (racine du dépôt, exclusions et chemins)" do
    stdout, stderr, status = Open3.capture3(File.join(TEST_ROOT, "bin/lint-views"), chdir: @dir)
    assert_empty stderr
    assert status.success?, "bin/lint-views lancé hors du dépôt doit rester vert : #{stdout}"

    excluded = Array(rubocop_config.dig("Bipcarte/NoViewPartials", "Exclude"))
    legacy = excluded.first
    if legacy
      stdout, _stderr, status = Open3.capture3(File.join(TEST_ROOT, "bin/lint-views"), legacy, chdir: @dir)
      assert status.success?, "l'exclusion legacy #{legacy} doit rester appliquée hors du dépôt : #{stdout}"
    end

    offending = File.join(@dir, "app/views/home/index.html.erb")
    FileUtils.mkdir_p(File.dirname(offending))
    File.write(offending, '<%= render "home/new_partial" %>')
    stdout, _stderr, status = Open3.capture3(File.join(TEST_ROOT, "bin/lint-views"), offending, chdir: @dir)
    refute status.success?
    assert_includes stdout, "app/views/home/index.html.erb:1:"
  end

  test "relative_path affiche le chemin par rapport à la racine du linter" do
    linter = Bipcarte::NoViewPartialsLinter.new(root: @dir)
    path = File.join(@dir, "app/views/home/index.html.erb")

    assert_equal "app/views/home/index.html.erb", linter.relative_path(path)
  end
end
