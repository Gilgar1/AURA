# MYSNR Strategy: Specification for the MQL5 Expert Advisor (v0.95, not final)

## 0. Instructions to the coding AI (read first)

1. This document is the only source of truth. The strategy belongs to its owner, who dictates what is in it.
2. Do not add indicators, filters, confirmations, optimisations, concepts or terminology that are not written here. Do not reinterpret or improve anything.
3. Do not fill gaps with assumptions. Section 11 lists the open items. **Implement nothing that depends on an open item.** Leave a `TODO(O#)` stub and ask the owner.
4. Every number in this document is an input variable (Section 8). Nothing is hard-coded.
5. Percentages always mean a fraction of the reference wick length L (Section 2).
6. Log every decision with its reason (Section 7).

---

## 1. Candles

- Bullish candle: close is higher than open.
- Bearish candle: close is lower than open.
- Decide using open and close prices only, never candle colours.
- A candle whose close equals its open is neither, so it cannot be part of a pair.

## 2. Support and resistance

**Support:** a bearish candle immediately followed by a bullish candle. It exists only once the bullish candle has closed.

**Resistance:** a bullish candle immediately followed by a bearish candle. It exists only once the bearish candle has closed.

Check every newly closed candle against the one before it. Supports and resistances are independent of each other.

**Reference wick (only the pair's own wicks count):**

| | Resistance | Support |
|---|---|---|
| Wicks considered | the two upper wicks only | the two lower wicks only |
| Reference wick | the highest wick (highest high), not the longest | the lowest wick (lowest low), not the longest |
| 0% | top of the body of the candle owning that wick, i.e. max(open, close) | bottom of that body, i.e. min(open, close) |
| 100% | the wick tip (its high) | the wick tip (its low) |
| Percentages grow | upwards | downwards |

L = distance between 0% and 100%. There is no minimum or maximum L. Percentages beyond 100% and below 0% are valid.

```
resistance: price(p) = base + L * p/100        support: price(p) = base - L * p/100
```

The reference wick is fixed when the level forms. Everything is judged on **price**, tick by tick. The candle-body look on TradingView is only how price appears on a chart.

## 3. Level lifecycle

- The candle that forms right after the pair is **candle number 1**.
- A level is valid while no more than **X = 20** candles have formed since the pair. X is an input and applies to both support and resistance. **[O8]**
- **Rejection:** price makes a wick beyond 0%.
- **Confirmation:** only the **first candle** whose wick crosses 0% is eligible.
  - Support: that candle must close **above** 50% (shallower than 50%).
  - Resistance: that candle must close **below** 50% (shallower than 50%).
  - If it fails, the level is invalid. Later candles cannot provide confirmation for that level.
  - Whether a later candle can still invalidate a confirmed level is open. **[O3]**
- **Trades can be taken only once price reaches 50%.** A wick that crosses 0% but not 50% creates no trade, and the level stays valid. A later candle's wick that reaches 50% is a valid point to trade.
- "Reaches" means touches or passes (50% or more, 75% or more, 100% or more).
- When a level becomes invalid or its X candles run out, delete all pending orders for that level. Trades already open are left untouched until TP or SL.
- A level produces **one trade only**. After its trade closes, win or lose, the level is never traded again.
- Several levels can be active at once, including overlapping ones, and all of them trade independently. Support and resistance trade independently of each other. Buys and sells can be open together.

## 4. Entries and stop loss

Pending orders: **buy stop for support, sell stop for resistance. No other order types.**

Let `ext` = how far price has gone beyond 0% in the level's direction, as a percentage of L.

```
if ext >= 50:
    T     = floor(ext / 25) * 25      # deepest quarter level reached
    entry = T - 25                    # the stop order's level
    SL    = entry + 50                # = T + 25, set immediately on activation
```

- Use this logic for any depth. Never stop at a fixed number of levels.
- Each time T increases, delete the current stop order immediately and place the new one at the new entry. The order never moves back to a shallower level.
- Every order, SL and TP sits on a quarter level (25%, 50%, 75%, 100%, 125% ...).
- If the order is not activated and the candle closes, delete it immediately when the next candle begins to form. **[O7]**
- When price reverses and activates the stop order, the trade opens and the SL is set at once. **The SL never moves afterwards.**
- If price gaps past the entry, or the broker refuses the order, enter at market. **[O15]**
- No spread adjustment. Use the chart's own prices.

| ext reached | T | entry | SL |
|---|---|---|---|
| below 50 | no order | | |
| 50 to under 75 | 50 | 25 | 75 |
| 75 to under 100 | 75 | 50 | 100 |
| 100 to under 125 | 100 | 75 | 125 |
| 125 to under 150 | 125 | 100 | 150 |
| 225 to under 250 | 225 | 200 | 250 |

## 5. Two positions per trade

Every time a stop order is placed, two identical orders are placed at the same level, with the same entry and same SL. They differ only in TP:

- Position 1: TP 50% of L beyond entry (1:1 risk-to-reward).
- Position 2: TP 200% of L beyond entry (1:4 risk-to-reward). **[O9]**
- Both TP values are inputs. The SL distance is 50% of L.
- Nothing else is done to either position. If price reaches 1:1 and then returns to the SL, position 1 won and position 2 lost the same amount, so the net result is zero. That is the strategy's logic, not a moved stop.

## 6. Position size and risk limits

- Risk per position: **2.5% of balance** (input). Lot size comes from the SL distance, so each position risks 2.5% as closely as possible. Dollars per pip differ between pairs, so read tick size and value per symbol and never hard-code them. **[O11]**
- If even the minimum lot risks more than 2.5%, take both positions anyway. **[O11]**
- Maximum open risk: **25% of account size** (input). While it is reached, take no new trades until it is possible again. **[O12]**
- Maximum daily loss: **20% of account size** (input). When balance reaches it, instantly close all trades and delete all pending orders. **[O12]**
- There is **no fixed limit on the number of trades**. These two risk limits are the owner's risk management policy. Do not hard-code 100 trades or 200 positions, but the EA must be able to manage that many (and more) at once, so use dynamic data structures.

## 7. Time, news, start-up, output

- Trade Monday to Friday, from market open to market close. Close all trades 30 minutes before market close. **[O13]**
- No new trades within 3 hours before or after NFP, CPI or FOMC. Use whatever is easiest to implement (MT5's built-in economic calendar). **[O14]**
- Symbol and timeframe are chosen when the EA starts. Run several instances for several pairs.
- On start or restart, scan the last 20 candles for levels still valid under these rules, and track only those. Use new levels from then on.
- Draw levels and their percentages on the chart, if possible.
- Log every decision with its reason.
- Send alerts for all important events, choosing whatever is easiest to implement.
- A GUI admin dashboard will later manage pairs, timeframes and settings per account or portfolio, so keep every setting externally configurable.
- Simultaneous buys and sells on one symbol require a **hedging** account type in MT5. **[O16]**

## 8. Inputs (all configurable)

X candles (20), ladder step (25), trade-taking threshold (50), entry offset (-25), SL offset (+50), TP1 distance (50), TP2 distance (200), risk per position (2.5%), max open risk (25%), max daily loss (20%), news window (3 hours), close before market close (30 minutes), symbol, timeframe.

## 9. Removed from the strategy (do not code)

Dynamic SL, re-entry after a stop loss, moving the SL, trailing, break-even moves, any trade-count limit, and every other idea not written in this document.

## 10. Worked examples (use as tests)

**Support:** base = 40000, tip = 39900, so L = 100.
- Price falls to 39940 (ext 60): buy stop at 25% = 39975, SL at 75% = 39925, TP1 = 40025, TP2 = 40175.
- Price falls to 39770 (ext 230): T = 225, buy stop at 200% = 39800, SL at 250% = 39750, TP1 = 39850, TP2 = 40000.
- Price falls to 39940 (ext 60), then on to 39920 (ext 80): the buy stop at 25% (39975) is deleted and replaced at 50% (39950); if it fills, SL = 100% = 39900.

**Resistance:** base = 40000, tip = 40080, so L = 80.
- Price rises to 40050 (ext 62.5): sell stop at 25% = 40020, SL at 75% = 40060, TP1 = 39980, TP2 = 39860.

**Confirmation:** a support whose first candle crossing 0% closes at 30% depth passes. One that closes at 60% depth is invalid, and its pending orders are deleted.

---

## 11. Open items (implement nothing here until the owner answers)

| ID | Gap |
|---|---|
| O3 | After the first candle confirms a level, can a later candle that closes beyond 50% invalidate it? (Earlier answer Q12 said any candle; the newest answer covers only the first.) |
| O7 | At the start of each new candle, if price is still beyond 50%, is the stop placed at once from the current price, or only when price reaches a quarter level inside that candle? Does the deepest level reset every candle? |
| O8 | With X = 20, can a rejection in candle 20 trade, or in candle 21? |
| O9 | "At least 1:4": is TP2 a fixed input defaulting to 200%, which you can raise? |
| O10 | If the two candles of a pair share the same high (resistance) or low (support), which is the reference wick? |
| O11 | Q33 says "no" to rounding lots down. How should lots be rounded? Q32 reads "take both anyway?" with a question mark: confirm. |
| O12 | Open risk: does it count pending orders, and is it computed from SL distance? Daily loss: which time zone and day boundary, measured from start-of-day balance, realised only? |
| O13 | "Market close": the daily session end or the weekly close? What happens to pending orders then, and when does trading resume? |
| O14 | News: which currencies or countries count for each pair? Does the window also stop already-placed pending orders from activating? |
| O15 | If the broker refuses the SL because it is too close to market, what should happen? |
| O16 | Is the MT5 account type Hedging? |

### Resolved (kept for audit)

| ID | Answer |
|---|---|
| O1 | Everything is judged on price. TradingView's candle-body look is only how price appears. |
| O2 | At 75% the order moves to 50%, above 100% it moves to 75%, and so on. SL is always entry + 50%. |
| O3 (first part) | Only the first candle crossing 0% is eligible for confirmation (Section 3). |
| O4 | Q17 + Q27: same stop-order entry at the 25% ladder, two positions, SL +50%, TPs +50% and +200%. |
| O5 | The SL never moves. "Break-even" is the net result of position 1 winning and position 2 losing. |
| O6 | No trade-count limit. The risk policy in Section 6 governs. |
