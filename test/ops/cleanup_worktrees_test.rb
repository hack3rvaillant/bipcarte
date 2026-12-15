require "test_helper"
require "open3"
require "rbconfig"
require "tmpdir"
require "fileutils"

# Script bin/cleanup-worktrees (COM-93) : supprime les worktrees dont la
# branche est mergée dans main et dont l'arbre est propre, sans jamais toucher
# aux worktrees non mergés, sales ou au répertoire courant.
class CleanupWorktreesTest < ActiveSupport::TestCase
  SCRIPT_PATH = Rails.root.join("bin/cleanup-worktrees").to_s

  setup do
    @tmpdir = Dir.mktmpdir("cleanup-worktrees-test")
    @repo = File.join(@tmpdir, "repo")
    FileUtils.mkdir_p(@repo)
    git("init", "-b", "main")
    git("config", "user.email", "test@example.com")
    git("config", "user.name", "Test")
    File.write(File.join(@repo, "README.md"), "initial\n")
    git("add", "README.md")
    git("commit", "-m", "initial")
  end

  teardown do
    FileUtils.remove_entry(@tmpdir) if @tmpdir && Dir.exist?(@tmpdir)
  end

  test "supprime un worktree mergé et propre ainsi que sa branche" do
    path = add_worktree("feat/merged", "merged.txt")
    merge_branch("feat/merged")

    output, status = run_cleanup

    assert status.success?, output
    assert_not Dir.exist?(path), "le worktree mergé doit être supprimé"
    assert_empty git("branch", "--list", "feat/merged")
    assert_match(/1 worktree\(s\) supprimé/, output)
  end

  test "conserve un worktree dont la branche n'est pas mergée" do
    path = add_worktree("feat/unmerged", "unmerged.txt")

    output, status = run_cleanup

    assert status.success?, output
    assert Dir.exist?(path), "le worktree non mergé doit être conservé"
    assert_not_empty git("branch", "--list", "feat/unmerged")
    assert_match(/non mergé/, output)
  end

  test "conserve un worktree mergé mais sale et garde sa branche" do
    path = add_worktree("feat/dirty", "dirty.txt")
    merge_branch("feat/dirty")
    File.write(File.join(path, "wip.txt"), "travail en cours\n")

    output, status = run_cleanup

    assert status.success?, output
    assert Dir.exist?(path), "un worktree sale ne doit jamais être supprimé"
    assert File.exist?(File.join(path, "wip.txt"))
    assert_not_empty git("branch", "--list", "feat/dirty")
    assert_match(/modifications en cours/, output)
  end

  test "ne supprime rien en mode dry-run" do
    path = add_worktree("feat/dry", "dry.txt")
    merge_branch("feat/dry")

    output, status = run_cleanup("--dry-run")

    assert status.success?, output
    assert Dir.exist?(path)
    assert_not_empty git("branch", "--list", "feat/dry")
    assert_match(/dry-run/, output)
  end

  test "supprime le worktree mergé mais jamais le worktree principal" do
    path = add_worktree("feat/other", "other.txt")
    merge_branch("feat/other")

    output, status = run_cleanup

    assert status.success?, output
    assert Dir.exist?(@repo), "le worktree principal doit rester intact"
    assert_not Dir.exist?(path)
  end

  test "conserve une branche fraîche basée sur main sans commit propre" do
    path = File.join(@tmpdir, "fresh")
    git("worktree", "add", "-b", "feat/fresh", path, "main")
    git("branch", "--set-upstream-to=main", "feat/fresh")

    output, status = run_cleanup

    assert status.success?, output
    assert Dir.exist?(path), "une branche fraîche ne doit pas être supprimée"
    assert_not_empty git("branch", "--list", "feat/fresh")
    assert_match(/branche fraîche/, output)
  end

  test "conserve un HEAD détaché récent" do
    path = File.join(@tmpdir, "detached")
    git("worktree", "add", "--detach", path, "main")

    output, status = run_cleanup

    assert status.success?, output
    assert Dir.exist?(path), "un HEAD détaché récent doit être conservé"
    assert_match(/activité récente/, output)
  end

  private
    def git(*args)
      out, status = Open3.capture2e(git_env, "git", *args, chdir: @repo)
      raise "git #{args.join(' ')} a échoué : #{out}" unless status.success?

      out
    end

    # Neutralise GIT_DIR/GIT_INDEX_FILE éventuellement exportés par overcommit
    # pendant le hook pre-commit, sinon les git de test visent le dépôt principal.
    def git_env
      %w[GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_PREFIX].to_h { |key| [ key, nil ] }
    end

    def add_worktree(branch, file)
      path = File.join(@tmpdir, branch.tr("/", "-"))
      git("worktree", "add", "-b", branch, path, "main")
      File.write(File.join(path, file), "contenu\n")
      git("-C", path, "add", file)
      git("-C", path, "commit", "-m", "ajout #{file}")
      path
    end

    def merge_branch(branch)
      git("merge", "--no-ff", branch, "-m", "merge #{branch}")
    end

    def run_cleanup(*args)
      Open3.capture2e(git_env, RbConfig.ruby, SCRIPT_PATH, *args, chdir: @repo)
    end
end
