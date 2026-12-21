# Higgsfield

Midas shows available credits and the subscription plan for the account selected in the
[official Higgsfield CLI](https://github.com/higgsfield-ai/cli). This is the balance used for
generations on [higgsfield.ai](https://higgsfield.ai/me/settings). The developer API has a
[separate dollar balance](https://higgsfield.ai/blog/higgsfield-cli).

## Setup

1. Install the CLI with `brew install higgsfield-ai/tap/higgsfield` or use another official installation method.
2. Run `higgsfield auth login` in Terminal and complete sign-in.
3. Run `higgsfield account status --json` to check the account and credits. If a workspace is required,
   run `higgsfield workspace list`, then `higgsfield workspace set <workspace_id>` with the desired ID.
4. In Midas, turn on **Settings → Providers → Higgsfield**. Refresh after changing accounts or workspaces.

Midas looks for `higgsfield` on the login and process paths and in common local, Homebrew and npm
locations. Set `HIGGSFIELD_CLI_PATH` in the launching environment for a custom executable.
Midas ignores the short name `hf` because Hugging Face also uses it.

## What Midas reads

Each refresh runs only `higgsfield account status --json --no-color` with a 30-second timeout.
The CLI manages its own login. Midas does not read its credentials, select a workspace or submit jobs.

Account status provides `credits`, `email` and `subscription_plan_type`. Midas preserves fractional
credits and displays zero when reported. The balance can include top-ups. Account status supplies
no allowance or reset time, so this provider has no percentage ring, reset forecast or cost history.
Focus mode shows a compact credit count. Open the provider for the full amount.

The bundled CLI accepts `usage --provider higgsfield --source cli --format json`.
The balance is in `usage.higgsfieldCredits`.
