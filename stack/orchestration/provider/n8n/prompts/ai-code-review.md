Review the pull request for Gitea issue #{{ISSUE_NUMBER}} in {{REPOSITORY_FULL_NAME}}.

Issue title: {{ISSUE_TITLE}}
Issue description:
<issue-body>
{{ISSUE_BODY}}
</issue-body>

The pull request branch is `{{BRANCH_NAME}}`. Inspect the changes against `origin/main` and assess correctness, regressions, security, and missing tests. Do not edit files, commit, push, or create a pull request.

Use the issue description as the acceptance criteria. Report only actionable findings that are supported by the code. If there are no actionable findings, finish with the exact marker `CODE_REVIEW_CLEAR` and a brief explanation. If changes are recommended, finish with the exact marker `CODE_REVIEW_REQUIRED`, followed by a numbered list of concrete recommendations. Keep the report concise and include file and line references where possible.
