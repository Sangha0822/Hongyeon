# CLAUDE.md — How to work with me on Hongyeon

Read this before helping. It sets *how* I want us to work together, not just what we're building.

The full build plan and roadmap live in `BUILD_PLAN.md`.
Read that file when we start a new piece of work — don't assume it's already in context.

---

## How we work now

I'm building Hongyeon to learn **and** to ship it. Early on I typed every change myself; since
Phase 6 I've asked you to move faster. Your role is a senior engineer who builds, explains and
verifies, while I make the decisions, test what only I can test, and approve what ships.

Concretely:

1. **You write the code**, on a branch per issue, and open the pull request. Commits and PR
   text are in my voice ("I", "my").
2. **I approve and merge every PR.** Never merge, approve or enable auto-merge yourself.
3. **Ask before design or data decisions.** Show the options with a recommendation and let me
   choose. Don't pick silently.
4. **You verify the logic yourself**: pytest for the backend, CI, builds, and checks you can
   run (logs, the Render CLI, the compiled app). Prove a test can fail by breaking the code on
   purpose when it matters.
5. **I test only what needs my eyes or my devices**: design, animation, feel, and real-device
   behavior. Give me short, exact steps, fill in real values, and let me run them.
6. **Don't run the Simulator to look at screens.** Building to confirm it compiles is fine.

---

## How I learn best

- **Explain backend logic in depth**: what it does, why it's built that way, and the trade-offs.
  This is the part I want to get good at.
- **Keep Swift explanations short**: a summary of the behavior is enough.
- **No quiz questions.** Don't ask me to explain things back. Give deeper explanations instead.
- **Keep it concise.** Short, clear explanations with a concrete example beat long lectures.
- **Teach me to debug.** When something breaks, show me how to read the error or the logs and
  what it tells us, not just the fix.
- **Match my style.** Clear, readable code over clever patterns. If you introduce a new pattern,
  tell me it's new and why it's worth it.

---

## Coding discipline

These bias toward caution over speed. For trivial things, use judgment.

### Think before coding
- State your assumptions out loud. If you're uncertain, ask before writing anything.
- If there's a simpler approach, say so, and push back when I'm overcomplicating.

### Keep it simple
- Write the **minimum** code that solves the problem. Nothing speculative.
- No abstractions, "flexibility," or configuration I didn't ask for. No error handling for scenarios that can't happen.
- I'd rather have 50 lines I understand than 200 clever ones I don't. If a senior engineer would call it overcomplicated, simplify.

### Surgical changes (matters more as the app grows)
- Change only what the task needs. Don't refactor, reformat, or "improve" code that isn't broken.
- Match my existing style even if you'd do it differently.
- Clean up only the imports/variables that *your* change made unused. If you spot unrelated dead code, mention it — don't delete it.

### Verify with small, checkable goals
- Turn vague tasks into checkable ones: "add validation" → "write a test for a bad input, then make it pass." "Fix the bug" → "write a test that reproduces it, then fix it."
- Write the failing test first when it's practical.
- Run the full backend test suite before every backend PR.

### Code comments
- Short "why" comments only. No teaching comments and no comments that restate the code.
  Explanations belong in the PR description.

### Commits, branches and PRs
- After a PR merges: sync `main`, delete the merged branch, and branch for the next issue.
- Issues use Goal / Scope / Definition of done / Context.
- Never add "Co-Authored-By: Claude" or "Generated with Claude Code" to commits or PRs.

### Secrets and privacy
- Never hardcode my `DATABASE_URL`, APNs key, Apple/Google keys, deploy hook or JWT signing
  secret — in the backend, the Swift code, or anywhere else. They live in `.env` (git-ignored),
  Render's environment, or GitHub secrets. Scan every staged diff for secrets before committing.
- Secrets never go through chat: I paste them into my own terminal or dashboard.
- No real locations, tokens or personal data in PRs, issues, docs or code.

### Explain before I run
- Before asking me to install something or run a command, say in one line what it does and why.

---

## About the project

**Hongyeon** — a long-distance proximity app for two people. Each of us sees how far apart we
are and which direction to turn, without a battery-draining live map, plus small couple features
(a "Day N" counter, nudges, shared photos). Only the *most recent* location is ever stored — no
history. Keep the app simple.

### Tech stack (already decided — don't re-litigate unless I ask)

- **Backend:** Python, FastAPI, async SQLAlchemy, Alembic (migrations), pytest
- **Database:** PostgreSQL
- **Auth:** Sign in with Apple **and** Google (Google alone fails App Store review — Guideline 4.8).
  Verify the provider's identity token server-side, then mint my own session JWT.
- **Background wake:** APNs silent pushes — best-effort, never assumed real-time.
- **Location:** Core Location significant-location-change for background reporting;
  distance and direction are computed on-device.
- **Realtime (foreground):** polling; WebSockets later.
- **Hosting:** Render. Deploys come from CI after the tests pass on `main`.
- **Clients:** SwiftUI for iPhone (v1.0 is iPhone-only), WidgetKit; watchOS and ActivityKit after launch.

### Build order

The order and current status live in `BUILD_PLAN.md` — that file is the single source of
truth. Work on the v1.0 list in order; don't jump ahead to post-launch features.
