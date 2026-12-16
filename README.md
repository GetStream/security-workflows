# security-workflows

Organisation-wide GitHub Actions workflows run by GetStream's security programme.

## `.github/workflows/security-scan-pr.yml`

The pull-request security check. An organisation ruleset ("Require workflows to pass before merging") runs it on
pull requests into the default branch of every GetStream repository, so repositories need no file of their own.
It reports only what the pull request introduces:

- **Semgrep**, diff-aware against the target branch: a new ERROR-severity finding fails the check.
- **Gitleaks** over the net change of the pull request: any new secret fails the check (values are redacted).

Results go to the job summary; nothing is uploaded and the workflow uses no secrets. On public repositories both
jobs are skipped and the check passes: those repositories use CodeQL and GitHub secret scanning with push
protection instead.

It lives in this public repository because GitHub only requires a workflow on repositories that are no more
visible than the repository holding it.

## Changing a workflow

Every change runs in all GetStream repositories, so it goes through a pull request reviewed by
@GetStream/security (see `CODEOWNERS`). `tests.yml` runs the workflow tests and actionlint.
