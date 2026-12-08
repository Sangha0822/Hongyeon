# hongyeon
Building a long-distance proximity app for couples in public — iOS + watchOS (SwiftUI) frontend, FastAPI + PostgreSQL backend, with Sign in with Apple. A capstone project documenting the full journey from idea to App Store.

# 홍연 (Hongyeon)

[![Backend tests](https://github.com/Sangha0822/Hongyeon/actions/workflows/backend-tests.yml/badge.svg)](https://github.com/Sangha0822/Hongyeon/actions/workflows/backend-tests.yml)

> A long-distance app for couples — see how far apart you are and which way to turn,
> glanceable right from your Apple Watch.

**Hongyeon** (홍연) takes its name from the East Asian legend of the *red thread of fate* —
the invisible red thread said to connect two people who are meant to be together. The whole
app is built around that image: a single thread stretching across the distance between two
people, showing not just *how far* apart you are, but *which direction* your person is.

> **Status: in active development.** This repo documents the build from first commit to
> App Store — architecture decisions, dead ends, and all. Star it to follow along.

<!-- TODO: add a screenshot / demo GIF of the watch complication once the UI exists -->
<!-- ![Hongyeon demo](docs/demo.gif) -->

---

## What it does

Most long-distance couples don't need a live map following each other around all day — that's
battery-hungry and a little invasive. Hongyeon aims for something calmer: **ambient awareness**.

- **A red thread on your wrist.** An Apple Watch complication shows the distance and direction
  to your partner at a glance — *"5 mi away · updated 12m ago."*
- **Low-power by design.** The phone reports location only when you meaningfully move, using
  Core Location's significant-location-change service instead of constant GPS polling.
- **A live compass for the last stretch.** When you're close and actively trying to find each
  other, opening the watch app gives a real-time arrow that points the way.
- **Mutual, revocable, forgetful.** Both people opt in, either can stop sharing anytime, and
  only the *most recent* location is ever stored — never a history.

## Why I'm building it

This is a portfolio capstone I'm building to learn end-to-end product engineering — not just
to ship an app, but to understand every layer of one. It deliberately spans the hard parts:

- **Background execution & OS limits** — reliably reporting location without draining the battery.
- **Event-driven backend architecture** — a small API that routes location events between two
  devices and fans out push notifications.
- **Native Apple frameworks** — SwiftUI across iOS *and* watchOS, WidgetKit complications,
  ActivityKit Live Activities, and Core Location.
- **Doing auth and infrastructure properly** — Sign in with Apple, push certificates, deployment.

## How it works

The iPhone is the reliable **broadcaster**; the Apple Watch is the glanceable **viewer**. The
backend is a thin event router that stores only each user's latest location and best-effort
notifies their partner.

```mermaid
flowchart LR
    A["Partner A's iPhone"] -->|"moved (significant location change)"| B["FastAPI backend"]
    B -->|"overwrite latest only"| C[("PostgreSQL")]
    B -.->|"silent push (best-effort wake)"| D["Partner B's iPhone"]
    D -->|"fetch partner's latest"| B
    D -->|"distance + on-device bearing"| E["Apple Watch: complication + live compass"]
```

A few deliberate engineering choices worth calling out:

- **Silent push is treated as a best-effort freshener, not a real-time guarantee** — iOS throttles
  it, so the UI always shows *"updated X ago"* rather than pretending to be live.
- **The direction arrow is computed on-device**, because it needs the viewer's live compass
  heading, which only the device has. The server computes distance; the watch owns direction.
- **Privacy is the architecture, not a setting** — the database schema physically can't hold a
  location history because each update overwrites the last.

### Backend code structure

The FastAPI backend is organized so each file has exactly one job — a router per
feature area, shared services (database, push) that any router can use, and a
single security dependency protecting anything that needs a logged-in user.

[Interactive version with a step-by-step request trace](https://claude.ai/code/artifact/148725ae-e70a-415e-926b-24a6e074c042)

```mermaid
flowchart LR
    Client(["Incoming request"]) --> Main["main.py<br/>registers routers"]

    subgraph Routers["Routers (routers/)"]
        direction TB
        Auth["auth_routes.py<br/>/auth/apple, /auth/google, /me"]
        Loc["location.py<br/>/location"]
        Pair["pairing.py<br/>/pairing/create, /pairing/join"]
    end

    Main --> Auth
    Main --> Loc
    Main --> Pair

    Auth --> Dep["dependencies.py<br/>get_current_user"]
    Pair --> Dep

    subgraph Shared["Shared services"]
        direction TB
        AuthLib["auth.py<br/>token verification"]
        DB["database.py<br/>engine, async_session"]
        Models["models.py<br/>SQLAlchemy tables"]
        Push["push.py<br/>APNs client"]
    end

    Auth --> Shared
    Loc --> Shared
    Pair --> Shared
    Dep --> Shared
```

### Onboarding flow (planned — Phase 6)

How new and returning users get from first launch to the home screen: signing
in with Apple or Google, required pairing with a partner, an optional shared
anniversary, and the location permission. I mapped out every path, including
returning users, reinstalls, and declined permissions, before writing any code.

<details>
<summary><b>Show the onboarding flow diagram</b></summary>

![Onboarding flow diagram](docs/images/onboarding-flow.svg)

</details>

## Tech stack

| Layer | Technology |
|---|---|
| iOS + watchOS | SwiftUI, WidgetKit, ActivityKit, Core Location |
| Backend | Python, FastAPI, async SQLAlchemy, Alembic |
| Database | PostgreSQL |
| Auth | Sign in with Apple + Google (with a custom session JWT) |
| Push | Apple Push Notification service (APNs) |
| Hosting | Render |
| Testing | pytest |

## Roadmap

Built in phases that front-load the riskiest, least-glamorous parts first.

- [x] **Phase 0** — De-risk the core loop: location → backend → silent push → measure freshness
- [x] **Phase 1** — Backend + account pairing (FastAPI, PostgreSQL, auth, 6-digit pairing codes)
- [x] **Phase 2** — iOS location engine (significant-location-change reporting + permissions)
- [x] **Phase 3** — APNs silent push fan-out
- [x] **Phase 4** — UI & navigation design (real screens, real navigation)
- [x] **Phase 5** — Distance & direction on iPhone (real distance + on-device bearing math)
- [ ] **Phase 6** — Onboarding flow (name, sign-in, pairing, anniversary, location permission)
- [ ] **Phase 7** — Tap-to-notify "thinking of you" (first visible push in the project)
- [ ] **Phase 8** — Shared diary between partners
- [ ] **Phase 9** — Shared photo wall (photos hanging on a red-thread visual)
- [ ] **Phase 10** — watchOS app, complication, reusing Phase 5's distance/bearing math
- [ ] **Phase 11** — "You're close" Live Activity + live foreground compass
- [ ] **Phase 12** — Polish, WebSocket upgrade, iPhone widget (red-thread distance visual), App Store submission

## Running locally

Setup instructions will be added here as the backend and clients come together. (Secrets are
kept out of the repo entirely — configuration is via a local `.env` that is never committed.)

### Running the backend tests

The tests call the FastAPI app directly against a separate local PostgreSQL database. They never
contact Apple, Google, APNs or the production database: sign-in and push are replaced with fakes,
and session tokens are signed with a test-only secret.

One-time setup, from `backend/` with the virtual environment active:

```
createdb hongyeon_test
pip install -r requirements-dev.txt
```

Run them:

```
python -m pytest
```

Every run rebuilds the tables and empties them after each test. As a safeguard, the tests refuse to
start unless the database name ends in `_test`. To use a different database, set
`TEST_DATABASE_URL` (for example in CI).

GitHub Actions runs the same tests on every pull request and every push to `main`
(`.github/workflows/backend-tests.yml`), against a throwaway PostgreSQL container. It also builds
the schema from the Alembic migrations alone and runs `alembic check`, which fails if `models.py`
has a change that no migration covers. When these pass on a push to `main`, the workflow's
`deploy` job asks Render to deploy that exact commit through a Deploy Hook (stored as the
`RENDER_DEPLOY_HOOK_URL` repository secret), so a change that breaks the tests never reaches the
live server. Render's own auto-deploy is off: its "after CI checks pass" mode waits for every check
on a commit, and stopped deploying once GitHub Pages added its own checks.

### Deploying

Render starts the backend with `bash start.sh` (root directory `backend`). The script runs
`alembic upgrade head` and then starts uvicorn, so each deploy applies its own migrations before the
new code serves traffic. If a migration fails, the server never starts and Render keeps the previous
deploy running. Never delete a migration that has run in production: Alembic refuses to start when
the database is at a revision the code doesn't know. To undo a change, add a new migration.

When a change needs a new Render setting (like a new start command), merge first and wait until
Render shows that commit's deploy as live before saving the setting. A merged commit deploys only
after CI passes, but saving a setting redeploys right away, using the code that is already live.

## Following along

I'm documenting the whole journey — the reasoning behind each decision, not just the final code.
If that's interesting to you, the commit history is meant to be readable as a story.

## License

Released under the MIT License. See [`LICENSE`](LICENSE) for details.
