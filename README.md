# Tharaasu

**The bigger pack is not always the better deal.**

Tharaasu (Malayalam for *weighing scale*) is a public court for **pack traps**: the big pack that costs more per gram than
the small one. It runs entirely on [gno.land](https://gno.land). The website is the realm's `Render`, the verdict is a short
pure function anyone can read on chain, and every case is a permanent, numbered record.

- **Weigh** two packs from your own shop in the browser. It's free, with no transaction.
- **File** the case with one form, and it gets a number and a verdict.
- **Confirm** someone else's case by reading the same shelf. Agreements and disagreements are both kept and shown, never averaged.

> **Live on the Onyx testnet:** [onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu)
>
> One click to a verdict: [weigh two packs](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu:weigh?unit=g&as=500&ap=269&bs=900&bp=538) · [case 1](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu:case/1) · [evidence](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu:evidence) · [the rule](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu:rules) · [another realm reading Tharaasu](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/charts:tharaasu)

![Case 1 on gnoweb: the scale, the verdict and both packs](docs/images/case1.png)

## Why

From 16 Jul to 10 Nov 2026 I tracked chicken and egg prices on three Indian grocery apps (Zepto, Blinkit, Swiggy Instamart)
in Kochi every 30 minutes: 215 products and 620,000 readings. Comparing two pack sizes read in the **same minute, both in stock,
at the price you actually pay**:

- 19 of 44 pack pairs were a trap at least once.
- On Zepto, the 1.5 kg pack of Relish skinless curry cut cost more per kg than the 1 kg pack in **1,253 of 1,271** checks
  (17 Jul to 16 Sep).
- On Swiggy Instamart, 30 NOICE eggs cost more per egg than 12 in 1,543 of 2,929 checks, **even at the printed MRP**.
- Control: Nandu's curry cut on Blinkit was a trap in 1 check of 3,943.

The five clearest pairs are opened as cases 1 to 5, with weekly charts of what each pack cost per unit.

## What's on chain

| Path | What it is |
|---|---|
| `p/…/unitprice/v0` | The rule. `Judge(a, b Pack) (Verdict, error)` compares two packs with exact integer cross-multiplication (`bigPrice × smallSize > smallPrice × bigSize`), so there's no division and no rounding in the verdict. The selling price decides trap or fair; MRP, when given, says **structural** (dearer even at MRP) or **promo** (a discount on the small pack caused it). It also has money parsing (`"45.50"` → 4550) and formatting. |
| `p/…/chart/v0` | Integer-only SVG charts on `p/nt/svg/v0`: multi-series `Line` with gaps, horizontal `Bars`, and `Sparkline`. Every label is escaped. Reusable by any realm. |
| `r/…/tharaasu` | The court. `File`, `Confirm`, `GetVerdict` (readable by other realms), `Count`; pages for home, weigh, cases, case, evidence and rules. Each verdict links to the exact source line of `Judge`. |
| `r/…/charts` | Manual and playground for the chart package. Charts are drawn from numbers in the URL, such as `:line?a=3,5,4,8`. |

`…` = `g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh`

## Use it from your realm

```go
import (
	"gno.land/p/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/unitprice/v0"
	"gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu"
)

v, err := unitprice.Judge(
	unitprice.Pack{Size: 1000, Unit: unitprice.Gram, Price: 26800},
	unitprice.Pack{Size: 1500, Unit: unitprice.Gram, Price: 43500},
) // v.Kind == "trap", v.ExtraBps == 820
kind, extraBps, ok := tharaasu.GetVerdict(1)
```

[`r/…/charts:tharaasu`](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/charts:tharaasu) does exactly this live: it imports the Tharaasu realm and charts every trap case.

![Another realm charting Tharaasu's cases](docs/images/cross-realm.png)

## Try it

1. Open the realm in gnoweb and weigh two packs from your kitchen: sizes in grams, millilitres or pieces; prices as printed.
2. If it's a trap, or not, fill in shop, city and product and press **Submit (File Function)** with [Adena](https://adena.app).
3. Open any case and confirm it from a second address.

## Design notes

- **Exact verdicts.** Prices are integers in minor units (paise, cents). Sizes are capped at 100,000 and prices at 10⁹, so
  `price × size × 10⁴` always fits in `int64`. There are no floats anywhere, including the charts.
- **Selling price first.** Relish boneless breast is a trap at MRP (₹269 for 500 g, ₹538 for 900 g), but at the selling price
  (₹224, ₹394) the big pack was cheaper. Tharaasu calls it **fair**, because the shopper pays the selling price. That case is in the tests.
- **Seed data is evidence, not fixtures.** `gno/r/tharaasu/evidence.gno` is generated by `tools/build_evidence.py` from the raw
  archive. It holds weekly medians (paise per kg or per egg) and counts of trap checks. It is plain Gno source, readable in gnoweb.
- **Safe text.** Shop, city and product are trimmed, length-capped, and stripped to letters, digits, spaces and `. , - ' & /`
  (non-ASCII letters allowed, control and bidi characters dropped). Chart text is escaped, because SVG inside a base64 image
  is out of reach of gnoweb's sanitiser.
- **Storage.** Cases live in an `avl.Tree` keyed by a zero-padded number, and listing pages through it with
  `ReverseIterateByOffset`. Each filing locks a storage deposit from the filer.
- **Events.** `CaseFiled{id, verdict, extraBps}` and `CaseConfirmed{id, agrees}`.
- **Render cost** (measured with `gno test`): home ≈ 34M gas, a case ≈ 44M, evidence ≈ 216M. The query limit is 3,000M.

## Honest limits

- Receipts are self-reported; there's no photo proof. A confirmation is an address, not a person, and confirmations are
  shown as testimony, not proof.
- The seed data covers one city, two food categories and one tracker. Prices are what the apps showed a logged-out visitor
  at one address.
- Shrinkflation was checked for and not found (no tracked product changed size), so it is not claimed.

## Develop

```sh
cd gno
gno test ./p/chart ./p/unitprice ./r/tharaasu ./r/charts
gnodev local ./p/chart ./p/unitprice ./r/tharaasu ./r/charts   # http://127.0.0.1:8888
python3 tools/build_evidence.py history.jsonl gno/r/tharaasu/evidence.gno   # regenerate evidence
```

Built for the Gnome Tavern hackathon (December 2026). License: MIT.
