# Hongyeon design rules

Decided in #195 (December 2026), page by page, from layouts in real apps on Mobbin. The colours
and fonts stay as they are. What changed is the layout of each page and what's on it.

## Foundations

**Colour** (light only, in `Theme.swift`): paper `#F8F3EC`, cards `#FFFCF7`, ink `#825B52`,
muted `#866862`, lines `#E7DCD1`, the thread `#B74650`, blush `#D98C8D`, blossom `#F6D6D5`.
The thread is the only strong colour: primary buttons, thread art, errors. One red button per page.

Added to `Theme.swift` only when a page first needs them:

| Token | Hex | First needed by |
| --- | --- | --- |
| `threadDeep` | `#9A3842` | Initials in blossom circles (Home, Connected, Account) |
| `blossomDeep` | `#ECB4B4` | Petals (Connected C3) |

**Type:** Caveat for the wordmark, names and small handwritten notes. Cormorant Garamond for
headlines and big numbers, with one italic word in thread red at most. SF Pro for everything else.
Everything except the wordmark follows Dynamic Type.

**Alignment.** Pages built around art are centred: Welcome, Sign-in, Partner choice, Invite,
Connected, Location, Always location. Pages where you type or pick are left-aligned, with ← and
Skip in a top bar: Name, Anniversary, Enter code. The onboarding progress bar is always centred, on
every page, so it's easy to spot.

**Navigation.** After pairing, the app has a floating glass tab bar: **Home | Plans | Compass**.
Diary and Photos come after launch. Settings is the gear on Home.

## Pages

Each entry says what's on the page, top to bottom, and the Mobbin apps it came from. All
references are iOS.

### Onboarding

- **Launch, centred.** The thread heart with "Hongyeon" in Caveat under it, in the middle of the
  screen, like most apps' launch screens (Headspace, Flo). No spinner unless the answer is slow
  (over 1.5s, e.g. the server waking up), and then a small one fades in under the logo. The
  first launch after install waits for the heart to draw itself in (about 1.8s); later launches
  show it already drawn and open as soon as the app is ready.
- **Welcome (W2), centred.** Small wordmark, a big two-line serif headline ("However far, / the
  thread *holds.*"), a large thread-heart drawing, then "Get started" (red) and "I already have
  an account" (outlined). From Medium and Tolan.
- **Welcome, slide 2.** Swipe left: the thread runs edge to edge between "you" and "them",
  under "Close, however *far.*". Slide 1 says what Hongyeon feels like, slide 2 what it does.
  Kept after testing on the phone. From Plenty of Fish and Kitchen Stories.
- **Name (N3), left-aligned.** Progress bar, "What should we call you?", then the name you type
  shown large in Caveat on a red line, as if signed, with a Next pill above the keyboard. From
  Atoms.
- **Anniversary (A2), left-aligned.** ← and Skip in the top bar, the question, an iOS wheel
  picker in a cream card, and a live line in red Caveat: "That's Day 275 together". Continue at
  the bottom. From Sesame and Givingli.
- **Sign-in (S1).** Unchanged: envelope art, headline, Apple and Google buttons, privacy note.

### Pairing

- **Partner choice (P3), centred.** Two threads, one for each of us, drop in from the top
  corners. Their loose ends almost meet in the middle and drift in a light breeze. Touch anywhere
  on the art and the closer loose end follows the finger, springing back on release with a
  soft tap (T1, a small rope simulation). Until the thread is first touched, a translucent
  fingertip shows it can be pulled: it draws my loose end a little left and up, then lets go so it swings back toward the
  other thread, as if chasing it, every 8 seconds. Then the headline and two large
  cards: red "Invite your partner · Send a private code" and cream "I have a code · Enter the one
  they sent you". From WHOOP and Discord; the rope from Art in Swift's "Button on Ropes".
- **Invite (I3), centred.** The same two threads, but my partner's is only a faint dashed
  outline, and the two ends keep leaning in to attach, almost touching, then easing back. Then the code as one paper tile per character after "HY-", the
  expiry, Copy and Share as two equal buttons, and the waiting line. From Opal and Lyft.
- **Enter code (E2), left-aligned.** One box per character after "HY-", filling as I type, a
  Paste button and a Connect pill. A wrong code shakes the boxes with an error haptic. From
  Paired and Aave. (E3, a picture of the invite message, was tried and dropped.)
- **Connected (K1), centred.** The same two physics threads from Partner choice and Invite,
  with our names along them near the corners, swing in and tie in the middle with a firm tap.
  From then on they hang as one joined thread with a knot and two short tails, and a blossom
  watercolour wash blooms out behind the knot like ink on paper. Dragging the knot swings the
  whole thread. "Two ends, now *one thread.*" and the date we connected. (C2, C3 and a flat bow
  were tried and dropped.)

### Location

- **Location (L3), centred.** Headline and subtitle, a small paper copy of the iOS prompt with
  "Allow While Using App" highlighted and a soft ring pulsing around it, "Choose this on the
  next screen" in red Caveat, two small privacy promises, then one Continue. From Sesame and
  Google Health. No "Not now": a screen in front of a permission popup shouldn't offer a way to
  skip it (Apple's guidance, App Review 5.1.1); people say no in the popup itself, and the
  existing "That's okay" screen follows a Don't Allow.
- **Always location (AL2), centred.** "Stay close, even when it's *closed.*", then a "Next,
  you'll see" card copying the iOS prompt with "Change to Always Allow" ticked and pulsing, two
  small promises (light on battery, only the latest location), then Continue. From Polarsteps
  and Viator.

### After pairing

- **Home (HC): your dates on the thread.** Both names in Caveat with the gear. A red thread runs
  down the page with dates hanging on it: today ("Day 275 together"), our next three plans on
  their kind's icon ("In 18 days · Winter in Seoul · Seoul · Dec 20 – 27"), the next milestone
  ("In 25 days · Day 300"), and the anniversary ("Mar 14 · One year"), ending with "See all
  plans ›". Each date only appears once its data exists. The top of Home is kept free for couple
  photos when the photo wall arrives. A round red heart button ("Thinking
  of you") sits at the bottom right, above the tab bar: tap it as often as you like and the taps
  go out together as one nudge. Until notifications are allowed, a card at the top shows a paper
  copy of a nudge ("Alex sent you 12 hearts ♡") with Turn on. The photo wall after launch can hang on the same thread. From Canopi
  and Deepstash. If someone kept "While Using" when asked for "Always", a slim note at the top
  ("Updates only while Hongyeon is open · Turn on Always") opens Settings and goes away once
  Always is on; Compass shows the fuller card.
- **Plans tab.** "Plans" with a +, and Next | Past. Next starts with the next meetup as a paper
  ticket ("ALEX ✈ MINA", the title and place, FROM / TO, and a torn-off stub counting down "18
  DAYS", "TODAY", "DAY 3 OF 8"), from Delta and Apple Wallet. Then every other plan as a row: its
  kind's icon (✈ we meet, 📞 video date, 🎁 special day, ✦ other), when, the title, the place and
  days. A "not sure yet" plan is faded with "maybe"; when my partner marked it, it says "Mina's
  idea" and has a small heart I tap to say yes. Past lists finished plans, newest first. From
  Booking, Marriott and Mozi.
- **Adding a plan.** One question per screen with the onboarding progress bar: What are we
  planning? (four cards with hints) → What should we call it? (handwriting on a notebook line) →
  When? (a month calendar: tap the first day, then the last, like flight apps; Polarsteps,
  Airbnb) → Anything else? (place, note, not sure yet). Editing shows the same four questions
  on one page. Deleting asks first.
- **Compass tab.** "Which way to *name*", a paper compass whose needle points at your partner
  with their initial at the tip, the distance as a big serif number, and "Updated 12 min ago ·
  Refresh". Never imply the location is live. From Lumy and Slopes. A quiet "Pause sharing"
  button sits below; while paused, a card says so with a "Resume sharing" pill. When the partner
  has paused, the page says "*name* paused sharing · Paused since 9:41 PM" and shows no distance.
- **Account sheet (AC2).** A couple card first (initials joined by the thread, both names,
  "Together since Mar 14 · Day 275"), then rows for Anniversary, a "Share my location" switch
  (off = paused), Privacy Policy and Sign out. At
  the bottom, Disconnect and Delete account in thread red, each with one line saying what
  happens. From Brick and GoFundMe.
- **Anniversary sheet (AS2).** The same picker as onboarding (wheel and live Day N), with Save.
  Opens on the current date when changing it, from Home or from the Account sheet.

## Motion

Motion is part of the identity. Mobbin shows still screens only, so these rules take the before
and after states from its flows and design the movement between them. Every animation respects
Reduce Motion by showing its finished state, and repeating ones stop when their page is covered.

**Kept from today's app:** the thread drawing itself in (trim, 1.2–1.6s ease-in-out); the thread
heart's slow beat (scale 1 ↔ 1.04, 1.2s) after it's drawn; the pulsing
waiting dot on Invite; the direction turning over 1s (always by the shorter way round); and
0.2–0.3s cross-fades between states.

**New:**

- Partner choice and Invite: the two threads' loose ends drift; the closer end follows a finger
  (soft tap on grab and release) and springs back to almost meet in the middle. On Invite the
  ends lean in and ease back about every five seconds, trying to attach.
- Connected: the tips swing in and tie (medium tap at 1.8s), the wash blooms over 1.6s, then
  the joined thread sways and can be dragged by its knot.

| Where | What moves |
| --- | --- |
| Home | The thread draws down the page on open, and each date fades in as the thread reaches it. |
| Nudge | Each tap squeezes the button (spring, light haptic) and a small heart floats up. A bold "×N" stamp beside it pops bigger with every tap, and two seconds after the last tap it reads "Sent to *name* ♡". From Bump, Duolingo and How We Feel. |
| Heart jar | Hearts from my partner: a heart outline draws itself, the hearts fly up into it and fill it like a jar while "×N" counts up, signed "from *name*". Hearts sent while I was away add up into one jar. It plays only on Home (other tabs show a badge on Home), and leaving Home mid-jar clears it. From Bump and Instagram's heart bursts. |
| Milestones | On Day 100, 200, 300, one year and so on, the first open shows a one-time full-screen moment: the thread heart draws in, the number counts up, a few petals fall, then "Got it". From Beli, Numo and BitePal. |
| Compass | When the location is old, the needle fades to 40% and the freshness dot turns muted. It never looks live when it isn't. |
| Name | The red line under the name draws in from the left, and each new letter fades in as it's typed. |
| Anniversary | "That's Day N together" rolls its digits as the wheel turns (`.contentTransition(.numericText())`). |
| Codes | On Invite the tiles pop in one by one. On Enter code each typed box springs, and a wrong code gives a gentle shake, a red border and an error haptic. |
| Permissions | A soft ring pulses around the highlighted button in the copy of the iOS prompt. |

## Copy

- Talk to the two of you, warmly and briefly. The thread metaphor goes in headlines, not on
  buttons.
- Always say how old location data is. Say what privacy means in plain words.
- Curly apostrophes, a real ellipsis (…), and a middle dot (·) to join short facts.
