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
Skip in a top bar: Name, Anniversary, Enter code.

**Navigation.** After pairing, the app has a floating glass tab bar: **Home | Compass**. Diary
and Photos become the third and fourth tabs after launch. Settings is the gear on Home.

## Pages

Each entry says what's on the page, top to bottom, and the Mobbin apps it came from. All
references are iOS.

### Onboarding

- **Welcome (W2), centred.** Small wordmark, a big two-line serif headline ("However far, / the
  thread *holds.*"), a large thread-heart drawing, then "Get started" (red) and "I already have
  an account" (outlined). From Medium and Tolan.
- **Welcome, slide 2 (on trial).** The thread runs edge to edge between "you" and "them". Kept
  only if it feels right on the phone. From Plenty of Fish and Kitchen Stories.
- **Name (N3), left-aligned.** Progress bar, "What should we call you?", then the name you type
  shown large in Caveat on a red line, as if signed, with a Next pill above the keyboard. From
  Atoms.
- **Anniversary (A2), left-aligned.** ← and Skip in the top bar, the question, an iOS wheel
  picker in a cream card, and a live line in red Caveat: "That's Day 275 together". Continue at
  the bottom. From Sesame and Givingli.
- **Sign-in (S1).** Unchanged: envelope art, headline, Apple and Google buttons, privacy note.

### Pairing

- **Partner choice (P3), centred.** Loose-ends art and headline, then two large cards: red
  "Invite your partner · Send a private code" and cream "I have a code · Enter the one they sent
  you". From WHOOP and Discord.
- **Invite (I3), centred.** Loose-ends art, then the code as one paper tile per character after
  "HY-", the expiry, Copy and Share as two equal buttons, and the waiting line. From Opal and Lyft.
- **Enter code, left-aligned (two versions on trial).**
  - *E2:* one box per character after "HY-", a "Paste code" chip, and a Connect pill. From Paired
    and Aave.
  - *E3:* a picture of the invite message with an arrow at the code, then one large field. From
    Numo.
- **Connected, centred (two versions on trial).**
  - *C2:* both initials joined by a thread that draws in, "You're *connected.*", and both names in
    Caveat. From Runna and Base.
  - *C3:* a big thread heart with falling petals, the headline, and a card saying "Your Home
    starts at Day N", then "Go to Home". From Careem.

The versions on trial are built behind a temporary switch. I choose on my phone, and the
version I drop is deleted.

### Location

- **Location (L3), centred.** Headline and subtitle, a small paper copy of the iOS prompt with
  "Allow While Using App" highlighted, "Choose this on the next screen" in red Caveat, then Not
  now and Continue side by side. From Sesame and Google Health.
- **Always location (AL2), centred.** "Stay close, even when it's *closed.*", then a "Next,
  you'll see" card copying the iOS prompt with "Change to Always Allow" ticked, then Continue.
  From Polarsteps and Viator.

### After pairing

- **Home (HC): your dates on the thread.** Both names in Caveat with the gear. A red thread runs
  down the page with dates hanging on it: today ("Day 275 together"), the next meetup ("In 18
  days · You meet"), the next milestone ("In 25 days · Day 300"), and the anniversary ("Mar 14 ·
  One year"). Each date only appears once its data exists. A round red "Thinking of you" button
  floats beside the tab bar. The photo wall after launch can hang on the same thread. From
  Canopi and Deepstash.
- **Compass tab.** "Which way to *name*", a paper compass whose needle points at your partner
  with their initial at the tip, the distance as a big serif number, and "Updated 12 min ago ·
  Refresh". Never imply the location is live. From Lumy and Slopes.
- **Account sheet (AC2).** A couple card first (initials joined by the thread, both names,
  "Together since Mar 14 · Day 275"), then rows for Anniversary, Privacy Policy and Sign out. At
  the bottom, Disconnect and Delete account in thread red, each with one line saying what
  happens. From Brick and GoFundMe.
- **Anniversary sheet (AS2).** The same picker as onboarding (wheel and live Day N), with Save.

## Copy

- Talk to the two of you, warmly and briefly. The thread metaphor goes in headlines, not on
  buttons.
- Always say how old location data is. Say what privacy means in plain words.
- Curly apostrophes, a real ellipsis (…), and a middle dot (·) to join short facts.
