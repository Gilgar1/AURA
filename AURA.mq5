//+------------------------------------------------------------------+
//|                                                         AURA.mq5 |
//|     Modular, multi-account trading management system - master    |
//|                                                     version 0.04 |
//+------------------------------------------------------------------+
/*
=====================================================================
 AURA - DESIGN NOTES  (this file doubles as the README)
=====================================================================
 Think-out-loud space. Edit freely. Items are only binding once they
 are moved into section 9 (DECISIONS).

 ---------------------------------------------------------------
 1. WHAT AURA IS
 ---------------------------------------------------------------
 A modular, multi-account trading management system for MT5.
 Strategy EAs stay small and only decide WHEN to trade. AURA decides
 HOW MUCH, WHETHER it is allowed, WHERE the stop goes, and WHICH
 accounts mirror it. A web app is used to log in, monitor and manage
 trades, strategies and accounts.

 ---------------------------------------------------------------
 2. FOLDER LAYOUT (MQL5 side)
 ---------------------------------------------------------------
 AURA/
   AURA.mq5            this file: plan + (later) master entry point
   AURA_RM.mq5         existing 2R-step stop manager (v1.10)
   Common.mqh          logging, tick/price helpers, persistence,
                       GMT time helpers, instance lock
   RiskManager.mqh     CAuraRisk (section 5)
   TradeCopier.mqh     CAuraCopier (section 6)
   Bridge.mqh          link between the EAs and the local Windows
                       agent: telemetry out, commands and config in
                       (section 7)
 (plus, outside MQL5: the Windows agent process, section 7)

 Includes use quoted relative paths (#include "Common.mqh") so the
 whole AURA/ folder can be dropped into MQL5/Experts/ as one unit.

 ---------------------------------------------------------------
 3. SYSTEM PICTURE  (architecture decision "Option B", 2026-11-07)
 ---------------------------------------------------------------
   [ Next.js web app ]
          ^  WebSocket: live updates, FastAPI -> Next.js
          |
   [ FastAPI backend ] <---> [ PostgreSQL ]
          ^   ^                 persistent records + configuration
          |   |
          |   +-- HTTPS / REST: configuration, authentication,
          |       management commands
          |
          +------ persistent OUTBOUND WebSocket: real-time
                  communication, Windows agents <-> FastAPI
          |
   Windows desktop server
     Windows agent(s)  <--- local link (open, section 7) --->
     MT5 terminal A (account 1)    MT5 terminal B (account 2) ...
       AURA modules + strategy EAs   AURA modules + strategy EAs

 One terminal = one account, so multi-account means one AURA
 instance per terminal. All accounts are MT5.
 ---------------------------------------------------------------
 4. REFERENCE: DASHBOARD FEATURE LIST (input, NOT decisions)
 ---------------------------------------------------------------
 From a competitor-style copier dashboard description. What each
 item would demand from the MQL5 side:

 Account table (one row per account)
   - connection status, alias, login, balance, equity, daily
     floating PnL, role badge (Master / Slave)
     -> Bridge telemetry; role comes from backend config.
   (Platform type column is moot: everything is MT5.)

 Row actions
   - sync toggle: pause / resume copying on that account
   - flatten: close all positions on that account
   - re-authenticate: an EA cannot log a terminal in; needs a
     different mechanism (terminal restart by an agent?) - OPEN

 Per-account config
   - absolute drawdown floor (currency)
   - percentage drawdown limit (of daily start or absolute balance)
   - daily loss cap
   - take-profit target ceiling (lock in and halt)
   (The reference calls this "5-layer" but lists four; fifth layer
    unknown - OPEN)
   - symbol exclusion toggles
   - symbol suffix / prefix mapping per account

 Copier assignment
   - pick source and destination accounts
   - lot mode: fixed / multiplier ratio / equity ratio
     (slave equity / master equity)
   - slippage and delay guards

 Portfolio views
   - open positions grouped by symbol, exposure across accounts
   - news interceptor: cross-reference high-impact news times with
     account settings (reference text is cut off mid-sentence, the
     intended action is unknown - OPEN)

 ---------------------------------------------------------------
 5. RiskManager.mqh  (build first)
 ---------------------------------------------------------------
 - Daily drawdown limit (reference, reset time, soft + hard levels)
 - Equity protection (equity floor, % drawdown, daily loss cap,
   profit target ceiling, margin-level guard)
 - Position sizing (risk % / risk money -> lots, tick value/size,
   volume step/min/max, free-margin check)
 - Trailing SL (the 2R-step algorithm from AURA_RM, as a module)
 - Gate API: CanOpen(symbol, lots), Status() = OK / SOFT_LOCK /
   HARD_LOCK
 - Per-account RULE PROFILE, defined by the user when the account is
   added in the web app (accounts are a mix of prop-firm and regular
   broker accounts, so nothing is hard-coded to one firm). Arrives as
   config from the backend and is persisted locally. Fields to cover:
     account kind (prop / broker), daily loss basis (balance or
     equity at reset), reset hour + timezone, daily loss limit
     (% or currency), max total loss (% or currency, static or
     trailing), profit target, soft-warning level, breach action.
 Invariant to protect: AURA_RM never opens or closes trades. Any
 action that closes positions (flatten) must be an explicit,
 configurable mode, never the default.
 Default breach action for the daily drawdown limit: BLOCK TRADES
 (see section 9). What happens to positions already open at the
 moment of breach is still open (section 8).

 PROPOSED (not decided): limits are ENFORCED locally inside MQL5,
 so protection still works if the backend, network or bridge is
 down. The backend only sets config and receives telemetry.

 ---------------------------------------------------------------
 6. TradeCopier.mqh  (build second)
 ---------------------------------------------------------------
 - Master publishes: open, modify SL/TP, partial close, close, each
   tagged with the master position ID (idempotent).
 - Slave keeps a persisted master-ID -> slave-ticket map and
   resyncs on start.
 - Per-slave: lot mode, symbol exclusion + suffix/prefix mapping,
   slippage + latency guards, sync pause flag.
 - Every slave order passes that account's CAuraRisk gate.
 - Master and slaves share one Windows machine, so local
   transport (files in the common folder or local sockets) is
   possible.

 ---------------------------------------------------------------
 7. Bridge.mqh + Windows agent  (build last)
 ---------------------------------------------------------------
 Per the Option B decision the Windows side talks to the backend
 through an AGENT over an outbound WebSocket. The EAs themselves
 do not need internet access.
 Out (EA -> agent -> backend): account telemetry, trade open/close
      events (tagged account_id, strategy_id, basket_tag), limit
      status.
 In  (backend -> agent -> EA): config updates, pause/resume sync,
      flatten, kill-switch.
 Consequences worth keeping in mind:
   - No MQL5 WebRequest to the backend, so no URL whitelist for it
     and no blocking HTTP calls inside the EA.
   - Commands are pushed over the WebSocket, not polled.
   - The agent <-> EA link is still to be chosen (section 8).
   - Limits stay enforced locally in the EA, so a dropped
     WebSocket never switches protection off.
 ---------------------------------------------------------------
 8. OPEN QUESTIONS
 ---------------------------------------------------------------
 - At a daily drawdown breach, positions already open: left alone
   (and still trailed by the stop manager), or closed?
 - How long does the block last: until the next daily reset?
 - Agent <-> EA link on the Windows server (local sockets, files in
   the common folder, ZeroMQ, ...). Not decided.
 - One agent per machine or one agent per terminal? Not decided.
 - Where FastAPI and PostgreSQL are hosted. Not stated; an outbound
   WebSocket works either way.
 - Re-authenticate: how, given an EA cannot log in?
 - Fifth equity-protection layer; news interceptor action.

 ---------------------------------------------------------------
 9. DECISIONS
 ---------------------------------------------------------------
 2026-11-07  All accounts are MT5 only.
 2026-11-07  Web app stack: FastAPI + PostgreSQL + Next.js; used to
             log in, monitor and manage trades, strategies, accounts.
 2026-11-07  MQL5 side runs on a Windows desktop server.
 2026-11-07  Build order: Common -> RiskManager -> TradeCopier ->
             Bridge -> AURA.mq5 master entry point.
 2026-11-07  Accounts are a mix of prop-firm and regular broker
             accounts, all MT5. Rules are defined per account by the
             user when the account is added.
 2026-11-07  Daily drawdown limit reached -> block trades.
 2026-11-07  Transport (Option B): HTTPS/REST for configuration,
             authentication and management commands; persistent
             outbound WebSocket between Windows agents and FastAPI;
             PostgreSQL for persistent records and configuration;
             WebSocket for live updates FastAPI -> Next.js.

 ---------------------------------------------------------------
 10. BUILD CHECKLIST
 ---------------------------------------------------------------
 [ ] Common.mqh        (extract helpers from AURA_RM)
 [ ] RiskManager.mqh
 [ ] TradeCopier.mqh
 [ ] Bridge.mqh
 [ ] AURA.mq5 as master entry point

 ---------------------------------------------------------------
 11. CHANGELOG
 ---------------------------------------------------------------
 0.04  Option B transport recorded; Bridge reworked around a local
       Windows agent; open questions updated.
 0.03  Account types, per-account rule profile and daily drawdown
       breach action (block trades) recorded; open questions
       reduced.
 0.02  Stack and hosting recorded, dashboard reference mapped to
       modules, bridge section and open questions added.
 0.01  Plan only. No functional code.
=====================================================================
*/
#property copyright "AURA"
#property version   "0.04"
#property description "AURA master file. Plan only; no trading logic yet."

//--- future includes (uncomment as each module is built)
// #include "Common.mqh"
// #include "RiskManager.mqh"
// #include "TradeCopier.mqh"
// #include "Bridge.mqh"

int OnInit()
{
   Print("AURA | v0.04 plan stub loaded, no trading logic active");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
}

void OnTick()
{
}
//+------------------------------------------------------------------+
