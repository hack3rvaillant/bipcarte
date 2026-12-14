# frozen_string_literal: true

require "test_helper"
require "open3"
require "tmpdir"
require_relative "../../../lib/bipcarte/no_view_partials_linter"

class NoViewPartialsLinterTest < ActiveSupport::TestCase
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

  test "refuse render partial: avec locals" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render partial: "orders/card", locals: { order: @order } %>
    ERB

    assert_equal 1, lint(view).size
  end

  test "refuse render collection: et render d'une collection implicite" do
    view = write_view("app/views/home/index.html.erb", <<~ERB)
      <%= render partial: "orders/card", collection: @orders, as: :order %>
      <%= render @orders %>
    ERB

    assert_equal 2, lint(view).size
  end

  test "refuse render dans un helper Ruby et dans un composant ERB" do
    helper = write_view("app/helpers/orders_helper.rb", <<~RUBY)
      module OrdersHelper
        def order_row(order)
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

  test "accepte render de composant dans un helper Ruby" do
    helper = write_view("app/helpers/orders_helper.rb", <<~RUBY)
      module OrdersHelper
        def order_row(order)
          render Ui::OrderRowComponent.new(order: order)
        end
      end
    RUBY

    assert_empty lint(helper)
  end

  test "respecte les exclusions legacy" do
    view = write_view("app/views/admin/tables/new.html.erb", '<%= render "form", table: @table %>')
    linter = Bipcarte::NoViewPartialsLinter.new(root: @dir, excluded: [ "app/views/admin/tables/new.html.erb" ])

    assert_empty linter.lint_paths([ view ])
  end

  test "bin/lint-views sort en erreur si un partial est introduit, et en succès sur main" do
    repo_root = File.expand_path("../../..", __dir__)

    stdout, stderr, status = Open3.capture3(File.join(repo_root, "bin/lint-views"), chdir: repo_root)
    assert_empty stderr
    assert status.success?, "bin/lint-views doit être vert sur le dépôt : #{stdout}"

    offending = File.join(@dir, "app/views/home/index.html.erb")
    FileUtils.mkdir_p(File.dirname(offending))
    File.write(offending, '<%= render "home/new_partial" %>')

    stdout, _stderr, status = Open3.capture3(File.join(repo_root, "bin/lint-views"), offending, chdir: repo_root)
    refute status.success?
    assert_includes stdout, "Bipcarte/NoViewPartials"
    assert_includes stdout, "Partial interdit"
  end
end
