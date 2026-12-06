# Bring the video’s trading suite to Midnight Panda

## Goal
Make the demonstrated workflow real inside Midnight Panda while preserving its dark/orange identity, current accounts and licenses, and the chart analyzer as the main entry point. Reuse existing features where they already work; do not copy the other app’s name or artwork.

## Build
1. **Broker-fed analysis:** Add Pair Analysis and a phone-friendly Live Chart AI view using fresh candles from the account-bound MT4/MT5 bridge. Keep screenshot scanning separate. Show source, symbol, timeframe and last update; stale/offline data must produce a clear unavailable/insufficient-data state, never a guessed setup.
2. **Scheduled Algo Bot:** Add symbol/timeframe, strategy, scan cadence and risk/lot/position/trailing settings around the existing custom EAs. Require an explicit start, active license authorization, healthy paired terminal and demo account. Stop blocks new entries; every order remains deduplicated and logged. Live entries stay locked.
3. **Learning and practice:** Expand the Academy to 21 original lessons available offline, with a clearly simulated practice balance and no broker execution.
4. **Trade journal and community:** Preserve the existing community and manual journal. Feed only broker-confirmed execution/close results into trade history; do not present queued or ambiguous requests as fills. Add the mentor area according to the answer to the open content question, without implying a human authored AI notes.
5. **Navigation and verification:** Keep Analyze prominent, place supporting tools in the existing More menu, label sample data, add focused tests, and verify key screens and mobile layouts.

## Technical details
- Use the existing terminal bridge and MT4/MT5 EA as the authority for broker data and execution; do not introduce MetaAPI, browser-stored credentials, or simulated broker fills.
- Any new database tables/RPCs must be owner-scoped with RLS and atomic execution checks. The browser may configure a bot but cannot bypass terminal-side permits.
- Verify local flows and tests. A real demo fill/rejection, terminal reconnect behavior, and live unlock cannot be claimed until tested against the owner’s running MT4/MT5 demo terminal; live remains disabled meanwhile.