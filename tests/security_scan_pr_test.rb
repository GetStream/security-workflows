# Run with: ruby tests/security_scan_pr_test.rb
# Static checks of the pull-request security workflow. The images and the Gitleaks baseline are compared with
# the organisation scan (security-scan.yml) by the tests in GetStream/.github, which read this file.
require 'minitest/autorun'
require 'yaml'

class SecurityScanPrTest < Minitest::Test
  ROOT = File.expand_path('..', __dir__)
  PR_FILE = File.join(ROOT, '.github/workflows/security-scan-pr.yml')
  PR_WORKFLOW = YAML.load_file(PR_FILE)

  def test_pr_workflow_skips_public_repositories
    # The ruleset targets every repository; public ones must pass at once instead of queueing for the
    # private-only runner group.
    assert_equal %w[gitleaks semgrep], PR_WORKFLOW.fetch('jobs').keys.sort
    %w[semgrep gitleaks].each do |job|
      assert_equal "github.event.repository.visibility != 'public'", PR_WORKFLOW.fetch('jobs').fetch(job).fetch('if')
    end
  end

  def test_pr_workflow_runs_only_as_a_pull_request_check
    on = PR_WORKFLOW['on'] || PR_WORKFLOW[true]
    assert_equal %w[merge_group pull_request], on.keys.sort
    # No OIDC role and no secrets: the PR check reports in the job summary and uploads nothing.
    assert_equal({ 'contents' => 'read' }, PR_WORKFLOW.fetch('permissions'))
    code = File.readlines(PR_FILE, encoding: 'UTF-8').reject { |line| line.lstrip.start_with?('#') }.join
    refute_match(/\$\{\{\s*secrets\.|id-token|scan-report-upload|upload-artifact/, code)
  end

  def test_pr_workflow_is_pinned_runs_on_the_chat_pool_and_keeps_credentials_out_of_the_checkout
    text = File.read(PR_FILE, encoding: 'UTF-8')
    refute_match(/[:@]latest\b|@main\b/, text)
    PR_WORKFLOW.fetch('jobs').each do |name, job|
      assert_equal 'chat-amd64-2404', job['runs-on'], "job #{name}"
      job.fetch('steps').each do |step|
        next unless step['uses']
        assert_match(/@[0-9a-f]{40}\z/, step['uses'])
        assert_equal false, step.dig('with', 'persist-credentials'), "job #{name} must not persist credentials"
      end
      job.fetch('steps').each { |step| refute_match(/\$\{\{/, step['run'].to_s, "job #{name}: no expressions in shell") }
    end
    %w[semgrep/semgrep ghcr.io/gitleaks/gitleaks].each { |image| assert_match(/#{Regexp.escape(image)}@sha256:\h{64}/, text) }
  end

  def test_pr_workflow_compares_against_the_base_commit
    pr = File.read(PR_FILE, encoding: 'UTF-8')
    assert_includes pr, '--baseline-commit "$base"'
    assert_includes pr, '"--log-opts=--diff-merges=first-parent -1 HEAD"'
    # Cost must not grow with history: only the merge commit and its parents.
    assert_equal [2], PR_WORKFLOW.fetch('jobs').values.map { |j| j['steps'][0].dig('with', 'fetch-depth') }.uniq
  end
end
