require "test_helper"

# Sonde d'occupation disque (COM-42) : parse la sortie de `df -P`, testable sans
# dépendre du disque réel (runner injecté).
class OpsDiskUsageProbeTest < ActiveSupport::TestCase
  DF_OUTPUT = <<~DF
    Filesystem     1024-blocks     Used Available Capacity  Mounted on
    /dev/sda1         41152736 35385980   3840000      91% /
  DF

  test "retourne le pourcentage d'occupation parsé depuis df -P" do
    probe = Ops::DiskUsageProbe.new(runner: ->(_path) { [ DF_OUTPUT, "", success_status ] })

    assert_equal 91, probe.usage("/")
  end

  test "passe le chemin demandé au runner" do
    received = nil
    probe = Ops::DiskUsageProbe.new(runner: ->(path) { received = path; [ DF_OUTPUT, "", success_status ] })

    probe.usage("/rails/backups")

    assert_equal "/rails/backups", received
  end

  test "commande en échec : retourne nil" do
    probe = Ops::DiskUsageProbe.new(runner: ->(_path) { [ "", "df: no such file", failure_status ] })

    assert_nil probe.usage("/absent")
  end

  test "sortie illisible : retourne nil" do
    probe = Ops::DiskUsageProbe.new(runner: ->(_path) { [ "pas du df\n", "", success_status ] })

    assert_nil probe.usage("/")
  end

  test "sortie vide : retourne nil sans lever" do
    probe = Ops::DiskUsageProbe.new(runner: ->(_path) { [ "", "", success_status ] })

    assert_nil probe.usage("/")
  end

  test "sonde indisponible (commande absente) : retourne nil sans lever" do
    probe = Ops::DiskUsageProbe.new(runner: ->(_path) { raise Errno::ENOENT, "df" })

    assert_nil probe.usage("/")
  end

  private
    def success_status
      Struct.new(:success?).new(true)
    end

    def failure_status
      Struct.new(:success?).new(false)
    end
end
