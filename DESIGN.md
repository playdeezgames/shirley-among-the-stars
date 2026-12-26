# Shirley Among the Stars: design record

Started December 6, 2026. The vault note is `splorr/Games/Shirley Among the Stars.md`; the idea's history
is in its "The original idea" section.

## The user's decisions

- December 5, 2026: you go around calling people Shirley, and they tell you not to call them that.
- December 5, 2026: the name "Sugar Pimp Dorsey" is in the game. Sugar Pimp Dorsey insists on the full
  name (pitch 1) and is the boss the offended Shirleys complain to (pitch 2).
- December 5, 2026: the final showdown is won by calling Sugar Pimp Dorsey "Shirley".
- December 6, 2026: the direction is pitch C, "Shirley Among the Stars": an alien on a 1970s-styled
  space hauler, whose damaged briefing tape taught it that every human is "Shirley"; Dorsey is the
  ship's name-parsing intelligence and is undone by being called Shirley.
- December 6, 2026: "Start building".

Influences (tone only; no names, characters, quotes or likenesses from any of them): *Dark Star*,
*Silent Running*, *Zardoz*, *Phase IV*, 1970s sitcom set-ups (the alien roommate, the squad room).
The "don't call me Shirley" line is the *Airplane!* gag; the game borrows the pun, nothing else.

## Provisional (Claude's first playable, December 6, 2026; confirm with the user)

Everything below is a first pass to make the decisions above playable. None of it is settled.

- **Deck:** one top-down deck on a 20 by 14 grid of 12 px tiles: bridge (Dorsey's face), plants,
  drones, galley, hold, and a central corridor. Drawn shapes, no tileset; m5x7 font.
- **Shifts:** 5 shifts of 150 s, 5 crew aboard, job quotas 3, 3, 4, 4, 5. Each crew member has one job
  a shift in one of the four work rooms; addressed by the right name, they walk there and work 6 s.
- **Talking:** face or tap a crew member; a menu lists "Shirley" and every name you know. Shirley:
  they correct you (you learn the name) and 1 complaint. A wrong name: "Who's X?" and 2 complaints, no
  name learned. The right name: they go and do their job.
- **Crew change:** at each shift change 2 crew transfer out and 2 strangers come aboard. Names of the
  departed stay in your list for one shift (distractors), then lapse. Crew are told apart by look
  (jumpsuit colour, hair or hat, hair colour, glasses); no two aboard look the same.
- **Dorsey:** the menu is "Sugar Pimp Dorsey", "Dorsey", "Shirley". The full name reports the shift
  (ends it when the quota is met). "Dorsey": 2 complaints and Dorsey ignores you for 3 s. "Shirley"
  before the purge: 2 complaints ("NO SHIRLEY ABOARD").
- **Clock:** a shift that runs out with the quota unmet logs 2 complaints; the shift ends either way.
- **Purge:** starts when the log reaches 10 complaints, or after shift 5. The bridge door seals; you
  have 80 s. Crew addressed by the right name run to the door; 3 holding it force it open. Addressing
  Dorsey any way but Shirley costs 10 s. Calling Dorsey Shirley wins ("AM I SHIRLEY?"). The clock
  running out loses (ejected).
- **Controls:** arrows or WASD move, Space, Enter or E talks and confirms, Escape backs out; tap a
  tile to walk, tap a crew member or the face to walk over and talk; gamepad d-pad, A, B.

## Open

- The title ("Shirley Among the Stars" is the pitch's name; "Shirley" was the working name).
- Whether the provisional rules above stand, and the numbers.
- Saving, a score or best, a LootLocker feedback form (needs the user's decision on a LootLocker game).
