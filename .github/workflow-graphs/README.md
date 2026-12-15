# Workflows

The GitHub Actions workflows of this repository, and how they connect.
The table and diagrams are generated from the workflow files by
[workflow-graphs](https://github.com/nfdi4health/datashield-workflows) and
updated when the workflows change. For the details of a workflow, see
its file in `.github/workflows/`. Text outside the marked block is yours
and never overwritten.

<!-- workflow-graphs:overview:start -->
## All workflows

| Name | File | Runs on | Calls | Produces |
|---|---|---|---|---|
| DESCRIPTION Author Suggestions | `authors-suggest.yml` | PR opened, synchronize, reopened, ready_for_review into dev | nfdi4health/datashield-workflows › authors-suggest.yml@v1 | • Suggestion PR<br>• Comment on the PR — *only if: pull request* |
| Cleanup Suggestion Branch | `cleanup-suggestion-branch.yml` | PR closed | nfdi4health/datashield-workflows › cleanup-suggestion-branch.yml@v1 | Bot branch deleted — *only if: github.event.pull_request.head.repo.full_name == github.repository && (startsWith(github.event.pull_request.head.ref, 'bot-suggest/') \|\| startsWith(github.event.pull_request.head.ref, 'agent-suggest/'))* |
| Release Issues | `release-issues.yml` | PR closed | nfdi4health/datashield-workflows › release-issues.yml@v1 | — |
| Commit compatibility check | `commitlint.yml` | PR into dev | nfdi4health/datashield-workflows › commitlint.yml@v1 | Check: commit messages follow Conventional Commits |
| R CMD Check | `r-cmd-check.yml` | • PR into dev<br>• Weekly (Mon)<br>• Manual run | • nfdi4health/datashield-workflows › r-cmd-check.yml@v1<br>• nfdi4health/datashield-workflows › workflow-keepalive.yml@v1 | • Check: R CMD check passes<br>• Scheduled workflows kept enabled — *only if: scheduled run* |
| Release | `release-trigger.yml` | PR opened, synchronize, reopened, labeled into main | • nfdi4health/datashield-workflows › r-cmd-check.yml@v1<br>• nfdi4health/datashield-workflows › cran-wait-check.yml@v1<br>• nfdi4health/datashield-workflows › release-issues.yml@v1<br>• nfdi4health/datashield-workflows › merge-pull-request.yml@v1<br>• nfdi4health/datashield-workflows › create-issue.yml@v1<br>• nfdi4health/datashield-workflows › trigger-release-publish.yml@v1 | • Check: R CMD check passes — *only if: github.head_ref == 'dev' && (github.event.action != 'labeled' \|\| github.event.label.name == 'cran-hotfix')*<br>• PR merged — *only if: needs.check.result == 'success' && needs.cran-waiting-time.result == 'success' && needs.link-issues.result == 'success'*<br>• Issue for the PR author — *if check fails*<br>• starts **Publish Release** |
| Publish Release | `release-publish.yml` | Dispatch: release-publish | • nfdi4health/datashield-workflows › package-release.yml@v1<br>• nfdi4health/datashield-workflows › release-update-branch.yml@v1<br>• nfdi4health/datashield-workflows › cran-submit.yml@v1 | • Version commit, tag and GitHub release<br>• dev brought up to date with main, or a PR for it |
| Require Head Branch | `require-head-branch.yml` | PR into main | nfdi4health/datashield-workflows › require-head-branch.yml@v1 | Check: PR comes from dev |
| Workflow Graphs | `workflow-graphs.yml` | • Push to dev (only if: .github/workflows/\*\* changed)<br>• Manual run | nfdi4health/datashield-workflows › workflow-graphs.yml@v1 | • Commit on the branch — *only if: push*<br>• Note on the PR: runs on push only — *only if: pull request* |
| Implementer Timer | `implementer-timer.yml` | Dispatch: implementer-timer | nfdi4health/datashield-workflows › implementer-timer.yml@v1 | — |
| Issue Label Check | `issue-label-check.yml` | issues | nfdi4health/datashield-workflows › issue-label-check.yml@v1 | Approval label removed, with a comment |
| Issue Triage | `issue-triage.yml` | • issues<br>• issue_comment | nfdi4health/datashield-workflows › issue-triage.yml@v1 | Triage comment on the issue — *only if: !github.event.issue.pull_request && (github.event.action != 'labeled' \|\| github.event.label.name == 'bot-triage')* |

## Events

What each event starts: the workflows (bold), what they produce (dashed boxes) and the workflows they start in turn (dotted arrows). **only if:** — happens only under this condition, e.g. when these files changed; **skipped:** — doesn't happen in this case. A label on an arrow applies to that arrow only ("if check fails").

### PR opened, synchronize, reopened, ready_for_review into dev

*When a pull request into dev is opened, synchronize, reopened, ready_for_review.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["PR opened, synchronize,<br/>reopened, ready_for_review<br/>into dev"])
  wf_authors_suggest_yml["<b>DESCRIPTION Author<br/>Suggestions</b>"]
  ev --> wf_authors_suggest_yml
  out_1(["Suggestion PR"]):::outcome
  out_2(["Comment on the PR"]):::outcome
  wf_authors_suggest_yml --> out_1
  wf_authors_suggest_yml --> out_2
  classDef outcome stroke-dasharray: 4 3
```

### PR closed

*When a pull request is closed.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["PR closed"])
  wf_cleanup_suggestion_branch_yml["<b>Cleanup Suggestion Branch</b><br/>only if:<br/>github.event.pull_request.head.repo.full_name<br/>== github.repository &&<br/>(startsWith(github.event.pull_request.head.ref,<br/>'bot-suggest/') ||<br/>startsWith(github.event.pull_request.head.ref,<br/>'agent-suggest/'))"]
  ev --> wf_cleanup_suggestion_branch_yml
  wf_release_issues_yml["<b>Release Issues</b>"]
  ev --> wf_release_issues_yml
  out_1(["Bot branch deleted"]):::outcome
  wf_cleanup_suggestion_branch_yml --> out_1
  classDef outcome stroke-dasharray: 4 3
```

### PR into dev

*When a pull request into dev is opened or updated.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["PR into dev"])
  wf_commitlint_yml["<b>Commit compatibility check</b>"]
  ev --> wf_commitlint_yml
  wf_r_cmd_check_yml["<b>R CMD Check</b>"]
  ev --> wf_r_cmd_check_yml
  out_1(["Check: commit messages<br/>follow Conventional<br/>Commits"]):::outcome
  out_2(["Check: R CMD check passes"]):::outcome
  wf_commitlint_yml --> out_1
  wf_r_cmd_check_yml --> out_2
  classDef outcome stroke-dasharray: 4 3
```

### PR opened, synchronize, reopened, labeled into main

*When a pull request into main is opened, synchronize, reopened, labeled.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 70, "nodeSpacing": 40}}}%%
flowchart TD
  ev(["PR opened, synchronize,<br/>reopened, labeled into<br/>main"])
  wf_release_trigger_yml["<b>Release</b>"]
  ev --> wf_release_trigger_yml
  wf_release_publish_yml["<b>Publish Release</b>"]
  out_release_trigger_yml_check_1(["Check: R CMD check passes"]):::outcome
  out_release_trigger_yml_on_success_2(["PR merged"]):::outcome
  out_1(["Issue for the PR author"]):::outcome
  out_release_publish_yml_release_1(["Version commit, tag and<br/>GitHub release"]):::outcome
  out_2(["dev brought up to date<br/>with main, or a PR for it"]):::outcome
  wf_release_trigger_yml -- "only if:<br/>github.head_ref ==<br/>'dev' &&<br/>(github.event.action<br/>!= 'labeled' ||<br/>github.event.label.name<br/>== 'cran-hotfix')" --> out_release_trigger_yml_check_1
  out_release_trigger_yml_check_1 -- "only if:<br/>needs.check.result<br/>== 'success' &&<br/>needs.cran-waiting-<br/>time.result ==<br/>'success' &&<br/>needs.link-<br/>issues.result ==<br/>'success'" --> out_release_trigger_yml_on_success_2
  wf_release_trigger_yml -- "only if:<br/>needs.check.result<br/>== 'success' &&<br/>needs.cran-waiting-<br/>time.result ==<br/>'success' &&<br/>needs.link-<br/>issues.result ==<br/>'success'" --> out_release_trigger_yml_on_success_2
  out_release_trigger_yml_check_1 -- "if check fails" --> out_1
  out_release_trigger_yml_on_success_2 -. "dispatch: release-publish" .-> wf_release_publish_yml
  wf_release_publish_yml --> out_release_publish_yml_release_1
  out_release_publish_yml_release_1 --> out_2
  classDef outcome stroke-dasharray: 4 3
```

### PR into main

*When a pull request into main is opened or updated.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["PR into main"])
  wf_require_head_branch_yml["<b>Require Head Branch</b>"]
  ev --> wf_require_head_branch_yml
  out_1(["Check: PR comes from dev"]):::outcome
  wf_require_head_branch_yml --> out_1
  classDef outcome stroke-dasharray: 4 3
```

### Push to dev

*On a push to dev.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["Push to dev"])
  wf_workflow_graphs_yml["<b>Workflow Graphs</b><br/>only if:<br/>.github/workflows/#42;#42;<br/>changed"]
  ev --> wf_workflow_graphs_yml
  out_1(["Commit on the branch"]):::outcome
  wf_workflow_graphs_yml --> out_1
  classDef outcome stroke-dasharray: 4 3
```

### Dispatch: implementer-timer

*When the implementer-timer event is sent.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["Dispatch:<br/>implementer-timer"])
  wf_implementer_timer_yml["<b>Implementer Timer</b>"]
  ev --> wf_implementer_timer_yml
  classDef outcome stroke-dasharray: 4 3
```

### On a schedule

*On a schedule.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["On a schedule"])
  wf_r_cmd_check_yml["<b>R CMD Check</b><br/>weekly (Mon)"]
  ev --> wf_r_cmd_check_yml
  out_1(["Check: R CMD check passes"]):::outcome
  out_2(["Scheduled workflows kept<br/>enabled"]):::outcome
  wf_r_cmd_check_yml --> out_1
  wf_r_cmd_check_yml --> out_2
  classDef outcome stroke-dasharray: 4 3
```

### issues

*issues.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["issues"])
  wf_issue_label_check_yml["<b>Issue Label Check</b>"]
  ev --> wf_issue_label_check_yml
  wf_issue_triage_yml["<b>Issue Triage</b><br/>only if:<br/>!github.event.issue.pull_request<br/>&& (github.event.action !=<br/>'labeled' ||<br/>github.event.label.name ==<br/>'bot-triage')"]
  ev --> wf_issue_triage_yml
  out_1(["Approval label removed,<br/>with a comment"]):::outcome
  out_2(["Triage comment on the<br/>issue"]):::outcome
  wf_issue_label_check_yml --> out_1
  wf_issue_triage_yml --> out_2
  classDef outcome stroke-dasharray: 4 3
```

### issue_comment

*issue_comment.*

```mermaid
%%{init: {"flowchart": {"rankSpacing": 140, "nodeSpacing": 45}}}%%
flowchart LR
  ev(["issue_comment"])
  wf_issue_triage_yml["<b>Issue Triage</b><br/>only if:<br/>!github.event.issue.pull_request<br/>&& (github.event.action !=<br/>'labeled' ||<br/>github.event.label.name ==<br/>'bot-triage')"]
  ev --> wf_issue_triage_yml
  out_1(["Triage comment on the<br/>issue"]):::outcome
  wf_issue_triage_yml --> out_1
  classDef outcome stroke-dasharray: 4 3
```
<!-- workflow-graphs:overview:end -->
