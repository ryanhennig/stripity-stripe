# AGENTS.md

`stripity_stripe`: an Elixir client for the Stripe API, published to Hex. Most resource modules are **generated** from Stripe's OpenAPI spec; a small hand-written core handles HTTP, conversion, and webhooks.

## Generated vs hand-written

| Path | Kind | Edit by hand? |
|------|------|---------------|
| `lib/generated/*.ex` | Output of `mix stripe.generate` (one module per Stripe resource, `Stripe.Customer` etc.) | No: fix the generator and regenerate. |
| `priv/openapi/spec3.sdk.json`, `.latest-tag-stripe-openapi-sdk` | Pinned Stripe spec and its tag | Only via the codegen flow below |
| `lib/openapi/**`, `lib/mix/tasks/generate.ex`, `lib/open_api.ex` | The generator (phases: parse → build_modules → build_operations → build_documentation → compile → version) | Yes |
| `lib/stripe/**`, `lib/stripe.ex` | Core: `API` (HTTP via hackney), `Request` (composable request builder), `Converter` (response map → struct), `Entity`, `List`, `SearchResult`, `Config`, `Error`, `Webhook`, `WebhookPlug`, `WebhookHandler` | Yes |

A bug in a generated module (wrong function name, missing struct field, bad docs) means the generator is wrong. Change `lib/openapi/**`, run `make generate` from the repo root (the generator writes to a relative `lib/generated/`), and commit the generator change together with the regenerated output.

## Checks

Versions are pinned in `.tool-versions` (Elixir 1.19 / OTP 27). `mix.exs` declares `~> 1.11`, but CI's floor is 1.17: compile and test run on 1.17, 1.18, and 1.19; the other jobs run on 1.19 only.

```bash
mix compile --warnings-as-errors
mix format --check-formatted      # line_length 120; lib/generated is excluded
mix credo --strict                # lib/generated is excluded
mix dialyzer                      # slow first run; writes priv/plts/ (untracked, keep it out of commits)
mix deps.unlock --check-unused
mix test
```

All six run in CI and must be green. Run focused tests while iterating (`mix test test/stripe/core_resources/customer_test.exs`), the full set before finishing.

## Tests

Tests hit **stripe-mock** (`stripe/stripe-mock`, port 12111), not the real Stripe API. Even a single-file `mix test` needs it running.

- By default `test_helper.exs` launches stripe-mock itself via erlexec, so the `stripe-mock` binary must be on `PATH`; otherwise startup raises "Could not find stripe-mock".
- With your own instance, set `SKIP_STRIPE_MOCK_RUN=1` (any value skips the launch, including `false`), e.g. `docker run --rm -p 12111-12112:12111-12112 stripe/stripe-mock:latest`. Override URLs with `STRIPE_API_BASE_URL` / `STRIPE_API_UPLOAD_URL`.
- Tests are order-dependent: `test_helper.exs` pins `seed: 0`; run with that seed. Tests tagged `disabled: true` are excluded.
- Test modules `use Stripe.StripeCase`; assert outgoing requests with `assert_stripe_requested/3`.
- `Stripe.API` and `Stripe.Connect.OAuth` are Mox-mocked (`Stripe.APIMock`, `Stripe.Connect.OAuthMock`).
- Tests use the fake key `sk_test_123` (set in `test_helper.exs`); keep real Stripe keys out of the repo.
- CI's stripe-mock image tag lives in `.github/workflows/ci.yaml`.

## Updating to a new Stripe API spec (codegen)

`codegen.yml` was meant to do this nightly but has not committed since January 2024; spec bumps now land as manual PRs. To regenerate from the committed spec:

```bash
make generate
```

To move to Stripe's latest spec (needs stripe-mock running, since it runs the tests):

```bash
make run-all
```

Then set `.latest-tag-stripe-openapi-sdk` to the tag you generated from, and commit `priv/openapi/spec3.sdk.json`, `.latest-tag-stripe-openapi-sdk`, and `lib/generated/` together. A spec bump produces a very large diff in `lib/generated/`; review the generator and test changes, and skim the generated diff for deleted or renamed functions (breaking changes for users).

## Conventions

- **Commits**: Conventional Commits, linted on PR commits by commitlint (`.commitlintrc.yml`): `feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert`, header ≤ 100 chars, optional scope (`fix(generator): ...`). Keep PR titles conventional too, since squash-merge uses them. release-please builds releases and `CHANGELOG.md` from these; the Makefile's `gen-changelog` target is legacy.
- **Synced files**: files headed "synced with beam-community/common-config" (`.formatter.exs`, `.commitlintrc.yml`, most `.github/workflows/*`) are overwritten by a sync bot. Change them upstream.
- **Dependencies**: runtime deps are deliberately few (`hackney`, `jason`, `telemetry`, `uri_query`, optional `plug`). Dependabot bumps the rest; a new runtime dependency needs a stated reason.
- **Public API stability**: this is a library with downstream users. Treat changed signatures, removed functions, and changed struct fields in `lib/stripe/**` as breaking, and call them out in the PR description.
- **Docs and specs**: public modules and functions carry `@moduledoc`/`@doc`; add `@spec`s to new public functions. Listing a new module in `groups_for_modules` (`mix.exs`) is optional; unlisted modules land in the catch-all `Other` group.

## Where to look

- Requests and their options (`api_key`, `stripe_account`, `idempotency_key`, ...): `lib/stripe/request.ex`, `lib/stripe/api.ex`, `lib/stripe/config.ex`.
- JSON into structs: `lib/stripe/converter.ex`, which uses `Stripe.Util.object_name_to_module` (`lib/stripe/util.ex`) to map Stripe `object` values to modules.
- Webhook verification and Plug integration: `lib/stripe/webhook.ex`, `webhook_plug.ex`, `webhook_handler.ex`.
