# MYSNR Strategy

## Status and scope

This is a working draft based on the annotated chart examples in [PHOTOS](PHOTOS/). The images show support/resistance areas, candle-wick reactions, and consolidating candle groups; they do not define every execution or risk parameter. Treat the rules below as a testable baseline, not as confirmed historical rules. The examples include GBP/AUD on the 1-hour chart, but the intended symbols and timeframes have not been specified.

## Core idea

Look for price to react at a clearly identified support or resistance zone. A wick probing through a zone followed by a candle close back on the expected side may indicate rejection. Avoid treating a wick or candle pattern by itself as a signal when it is away from a meaningful level.

## Marking zones

- Mark areas around clear swing highs and swing lows where price has turned or stalled more than once.
- Treat a level as a zone, not a perfectly precise price; include the relevant wick extremes and nearby candle bodies.
- Keep the chart's existing zones visible and avoid adding a new zone for every minor fluctuation.
- Record the symbol, timeframe, zone bounds, and the evidence for each zone before evaluating a setup.

## Setup checklist

1. Price reaches a pre-marked support zone for a potential long, or resistance zone for a potential short.
2. A candle tests or briefly moves through the zone and closes back on the expected side. Prefer a clear rejection over a candle that closes decisively beyond the zone.
3. Wait for a closed-candle confirmation in the intended direction; do not enter solely because price touched the zone.
4. Check that the next opposing zone leaves enough room for the planned trade. Skip the setup if the available reward does not justify the predefined risk.
5. Define the entry, invalidation point, target, and position size before placing an order.

## Trade management

- Long idea: support holds and price confirms upward; invalidate the idea if price establishes itself below the support zone.
- Short idea: resistance holds and price confirms downward; invalidate the idea if price establishes itself above the resistance zone.
- Place the stop beyond the zone's invalidation boundary, with a volatility-appropriate buffer defined during testing.
- Use the next opposing support/resistance zone as a reference for the target. Specify any partial-exit or trailing-stop rules before testing; none are established by the source images.
- Set a fixed maximum risk per trade and a daily loss limit before live use. Do not increase risk to recover losses.

## No-trade conditions

- Price is moving between zones with no clear reaction at either boundary.
- The candle closes decisively through the zone, so the proposed rejection has failed.
- The setup is still forming; evaluate closed candles only.
- Spread, volatility, or nearby event risk makes the predefined stop or position size impractical.
- The next opposing zone leaves insufficient room for the planned reward-to-risk.

## Validation before use

The source images do not specify exact zone-construction rules, confirmation candles, entry timing, stop buffers, profit targets, risk limits, or session filters. Choose and document these values before backtesting; do not tune them against the same sample used to report performance. Test across multiple symbols and market conditions, include transaction costs, and forward-test on a demo account before considering live use. This document is a strategy specification draft, not financial advice or a claim of profitability.
