# Publishing `nombaone` to Hex

This is the whole job of shipping the Elixir SDK. It is written for someone who
programs but does **not** work in Elixir — no Elixir knowledge is assumed. You do
two things: a one-time setup, then a one-line release whenever you want to ship a
new version.

The package is **`nombaone`** on [Hex](https://hex.pm). Once it is live, Elixir
developers install it with `{:nombaone, "~> 0.1.0"}`.

---

## One-time setup (do this once, ever)

1. **Create a Hex account** at <https://hex.pm/signup> and turn on
   two-factor authentication in your account settings.

2. **Check the name is free.** Open <https://hex.pm/packages/nombaone>. If it
   says "not found", the name `nombaone` is yours to claim. If someone already
   owns it, stop and tell the engineer.

3. **Create a publish key** on the Hex website (Hex no longer makes keys from
   the command line):
   - Sign in and open <https://hex.pm/dashboard/keys>.
   - Click **Generate**, give it a name like `nombaone-ci`, and grant it the
     **API** permission with **write** access.
   - It shows a long secret string **once** — copy it now.

4. **Put the repo on GitHub** at `github.com/nombaone/nombaone-elixir` (public).

5. **Add the secret to GitHub.** In the repo on GitHub:
   Settings → Secrets and variables → Actions → **New repository secret**.
   - Name: `HEX_API_KEY`
   - Value: the secret string from step 3.

That's it. You never touch a token again.

---

## Releasing a new version (the whole ritual)

1. Open `mix.exs`. Find the one line near the top:

   ```elixir
   @version "0.1.0"
   ```

2. Change the number (e.g. `0.1.0` → `0.1.1` for a small fix, `0.2.0` for new
   features). Follow [semantic versioning](https://semver.org): bug fix → last
   number, new feature → middle number, breaking change → first number.

3. Add a short note under `## [Unreleased]` in `CHANGELOG.md` describing what
   changed (optional but kind).

4. **Merge that change into the `main` branch.**

That is the entire release. When the change lands on `main`, GitHub Actions runs
the tests and publishes `nombaone` to Hex automatically. If you merge something
that does **not** change the version line, nothing is published — it is safe to
merge anything to `main`.

You can watch it happen under the repo's **Actions** tab; the "Publish" workflow
will show green when the new version is live.

---

## After it ships — the trust check

Anyone can confirm the release is real and healthy in two minutes:

1. Open <https://hex.pm/packages/nombaone> — the new version should be listed,
   with docs at <https://hexdocs.pm/nombaone>.

2. From a clean folder, prove it installs and works against the sandbox:

   ```bash
   mkdir /tmp/nombaone-check && cd /tmp/nombaone-check
   cat > check.exs <<'EOF'
   Mix.install([:nombaone])
   client = Nombaone.new(System.fetch_env!("NOMBAONE_API_KEY"))
   {:ok, page} = Nombaone.Customers.list(client, %{limit: 1})
   IO.puts("nombaone v#{Nombaone.version()} works — listed #{length(page.data)} customer(s)")
   EOF
   NOMBAONE_API_KEY=nbo_sandbox_… elixir check.exs
   ```

   A line like `nombaone v0.1.0 works …` means the published package installs
   from scratch and makes a real API call. Done.

---

## How do I know the SDK itself is correct?

Before any release, one test drives **every** SDK method against the live
sandbox and prints a plain report ending in a one-line verdict, e.g.:

```
78 methods | ok 69 | expected-errors 9 | DEFECTS 0
```

`DEFECTS 0` is the bar. Run it yourself any time with a sandbox key:

```bash
NOMBAONE_API_KEY=nbo_sandbox_… mix test --only integration
```

("expected-errors" are cases where the SDK correctly reported a real API error —
e.g. asking for a customer that doesn't exist. Those are the SDK working, not a
bug. Only `DEFECTS` count against a release.)
