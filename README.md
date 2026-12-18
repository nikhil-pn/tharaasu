# Tharaasu

**The bigger pack is not always the better deal.**

[![Watch the 93-second demo](docs/images/video-thumb.jpg)](https://youtu.be/e1O_8lvheuw)

**Demo video (93 s):** https://youtu.be/e1O_8lvheuw · **Live realm (Onyx testnet):** https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3

Tharaasu (Malayalam for *weighing scale*) is a public court for **pack traps**: the big pack that costs more per gram than
the small one. It runs entirely on [gno.land](https://gno.land). The website is the realm's `Render`, the verdict is a short
pure function anyone can read on chain, and every case is a permanent, numbered record.

- **Weigh** two packs from your own shop in the browser. It's free, with no transaction.
- **File** the case with one form, and it gets a number and a verdict.
- **Weigh a whole shelf**: up to eight sizes of one product, ranked by price per unit, with every trap on the shelf named. Works for any shop, any currency.
- **Confirm** someone else's case by reading the same shelf. The rule runs again on your prices, so a case is upheld or overturned by later readings, never averaged.
- **Put coins behind a case.** Anyone can fund a GNOT bounty on a case; the filer pays it to people who went back and confirmed it; funders can reclaim the unspent share once the case goes quiet.
- **Shops board**: every shop with a case, most traps first.

> **Live on the Onyx testnet:** [onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3)
>
> One click to a verdict: [rank a shelf of rice](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3:shelf?unit=g&sizes=1000,5000,10000,25000&prices=92,455,930,2380) · [weigh two packs](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3:weigh?unit=g&as=500&ap=269&bs=900&bp=538) · [case 1](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3:case/1) · [evidence](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3:evidence) · [the rule](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3:rules) · [another realm reading Tharaasu](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/charts/v3:tharaasu)

![Case 1 on gnoweb: the scale, the verdict and both packs](docs/images/case1.png)

## Why

From 16 Jul to 10 Nov 2026 I tracked chicken and egg prices on three Indian grocery apps (Zepto, Blinkit, Swiggy Instamart)
in Kochi every 30 minutes: 215 products and 620,000 raw readings. Of those, 13,573 are paired checks (two sizes of one product, same minute, both in stock); the realm stores those. Comparing two pack sizes read in the **same minute, both in stock,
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
| `r/…/tharaasu/v3` | The court (current). Adds re-judged confirmations (`Standing`), the shelf ranker, the shops board (`ShopStats`) and per-case GNOT bounties (`Fund`, `Reward`, `Reclaim`, `Bounty`). |
| `r/…/tharaasu/v2` | v2, kept live and unchanged; v3 fixes its shelf input checks and bounty accounting. |
| `r/…/tharaasu` | v1, kept live and unchanged: realms on gno.land are immutable, so upgrades ship as a new path. `File`, `Confirm`, `GetVerdict` (readable by other realms), `Count`; pages for home, weigh, cases, case, evidence and rules. Each verdict links to the exact source line of `Judge`. |
| `r/…/charts/v3` | Manual and playground for the chart package, plus `:tharaasu`, a page that imports the court and charts every trap case at render time. |
| `r/…/charts` | v1 of the manual and playground for the chart package. Charts are drawn from numbers in the URL, such as `:line?a=3,5,4,8`. |

`…` = `g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh`

## Proof it runs: transactions on Onyx

| Step | What happened | Tx |
|---|---|---|
| Confirm | A second address re-read case 1 from the archive (16 Sep 2026 05:36: ₹244 for 1 kg, ₹399 for 1.5 kg). The rule ran again: **still a trap, +9.01%**. | `G2w4XDTOoAo37rYoJQ0GJ46vycRrClE3aTAnqOWdyDc=` |
| Fund | 2 GNOT put behind case 1 (`BountyFunded`). | `ZlumEVxnI+sEHEPTXAP3NFfdmBA5bIjq2uzCzM/haMk=` |
| Reward | The filer paid 1 GNOT from the case's bounty to the confirmer (`BountyPaid`, coins moved by the realm's banker). | `JXFYP/pJ2V3eibGoE96x1qpBpLKWBf768GRbQJim8js=` |

Both addresses are the builder's test wallets; they show the flow works, not adoption.

![A whole shelf ranked by price per kg, every trap named](docs/images/shelf.png)

## Use it from your realm

```go
import (
	"gno.land/p/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/unitprice/v0"
	"gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3"
)

v, err := unitprice.Judge(
	unitprice.Pack{Size: 1000, Unit: unitprice.Gram, Price: 26800},
	unitprice.Pack{Size: 1500, Unit: unitprice.Gram, Price: 43500},
) // v.Kind == "trap", v.ExtraBps == 820
kind, extraBps, ok := tharaasu.GetVerdict(1)
stillTrap, readings, _ := tharaasu.Standing(1) // later readings that re-ran the rule
held := tharaasu.Bounty(1)                     // ugnot behind case 1
shops := tharaasu.ShopStats()
```

[`r/…/charts/v3:tharaasu`](https://onyx.testnets.gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/charts/v3:tharaasu) does exactly this live: it imports the Tharaasu realm and charts every trap case.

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
- **Events.** `CaseFiled{id, verdict, extraBps}`, `CaseConfirmed{id, agrees, verdict, extraBps}`, `BountyFunded{id, amount, bounty}`, `BountyPaid{id, to, amount}`, `BountyReclaimed{id, to, amount}`.
- **Coins.** `Fund` accepts coins only from a direct user call (`cur.Previous().IsUserCall()` with `unsafe.OriginSend()`), so another realm can't fake a payment. Payouts use a `BankerTypeRealmSend` banker on `cur`. Each case keeps its own ledger; a funder's refund is their share of what is left, and the arithmetic keeps the other funders' shares exact. Nothing pays out automatically, because a confirmation can't be proven: the filer chooses, and every payment is shown next to the reading it paid for.
- **Re-judging.** A confirmation stores the verdict the rule gives on the new prices. If a new price is above the filed MRP, the MRP is treated as changed and the reading is judged on selling price alone.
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
