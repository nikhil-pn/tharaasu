# Attack suite

Each attack is a test that tries to break the realm or the rule package and
checks that it refuses or stays safe.

- Realm attacks: `gno/r/tharaasu/zz_attack_test.gno`. The file name starts
  with `zz_` because realm state is shared between tests, and the older tests
  in `tharaasu_test.gno` expect the fresh seed state (5 cases, next case 6).
- Rule attacks: `gno/p/unitprice/attack_test.gno`.

Re-run:

```sh
cd gno/r/tharaasu && gno test -v -run TestAttack .
cd gno/p/unitprice && gno test -v -run TestAttack .
```

Results:

- **pass**: the realm refuses the attack or handles it safely.
- **known bug**: the attack works. The test is kept but skipped with `KNOWN BUG`.
  To see it fail, remove the `t.Skip` line.
- **known limit**: the attack works by design, or the realm cannot stop it.
  The test records what happens and passes.

## Bounty (bounty.gno)

| Test | What it tries | Expected defence | Result |
|---|---|---|---|
| RewardByNonFiler | Confirmer, funder and stranger each call Reward | Only the filer can pay | pass |
| RewardToNonConfirmer | Filer pays himself, a stranger, a funder, an empty address, or a confirmer of another case | `to` must have confirmed this case | pass |
| RewardMoreThanBounty | Pay 1 ugnot over the case bounty, the whole realm balance, or MaxInt64 | Amount must be at most this case's bounty, so other cases' coins are safe | pass |
| RewardZeroOrNegative | Pay 0, -1, -1 GNOT or MinInt64 (a negative would raise the bounty) | Amount must be 1 or more | pass |
| ReclaimBeforeTimeout | Reclaim at once and 1 block early | Refused until 50,000 quiet blocks, allowed exactly at 50,000 | pass |
| ReclaimTwice | Reclaim the same deposit twice | Deposit marked refunded; other funder's share untouched | pass |
| ReclaimByNonFunder | Stranger, filer, confirmer, a code realm, and a missing case try to reclaim | Only own unrefunded deposits count | pass |
| ReclaimRounding | 4 odd deposits by 3 funders, an odd reward, then all reclaim | Sum paid back equals the bounty left; each share within 2 ugnot of exact; nobody gets more than they put in | pass |
| ReclaimLateFunderDiluted | Funder A's deposit is paid out in full, then B funds, then A reclaims | A should get nothing | **known bug**: A takes half of B's deposit |
| FundFromCodeRealm | Fund called from an uploaded realm and from a `maketx run` script (coins would not reach this realm) | Only a direct user call can fund | pass |
| FundOutOfRange | Send 0, 1, below 0.1 GNOT, above 100 GNOT, MaxInt64, nothing, or only another denom; fund case 0 and -1 | Only 0.1 to 100 GNOT in ugnot; edges accepted | pass |
| FundCap50 | 51 deposits on one case | 51st refused; 50 x 100 GNOT keeps reclaim maths inside int64 | pass |
| PaymentCap100 | 101 rewards on one case | 101st refused | pass (see note 2) |
| ReclaimTimerGriefing | Fresh addresses confirm (or fund 0.1 GNOT) just before the timeout to delay reclaim | Bounded by 50 confirmations and 50 deposits per case | known limit |
| SybilConfirm | Filer confirms with a second address and pays the whole bounty to it | Cannot be proven on chain; page says "you are trusting the filer" and lists every payment | known limit |
| StrayCoins | Coins attached to File or Confirm, or an extra denom on Fund | Not credited to any bounty | known limit: the coins stay in the realm with no owner |

## Cases and confirmations (tharaasu.gno)

| Test | What it tries | Expected defence | Result |
|---|---|---|---|
| SelfConfirm | Filer confirms own case; confirmer confirms twice | Both refused | pass |
| ConfirmNonexistent | Confirm case 0, -1, 999999, MaxInt64, MinInt64 | "no case" | pass |
| ConfirmBadPrices | Empty, negative, zero, `1e9`, text, 3 decimals, 11 digits, over the cap | Price refused; a price above the old MRP drops the MRP | pass |
| TextInjection | Shop, city and product with newlines, `# H1`, table pipes, `[link](javascript:)`, images, `<script>`, backticks, `*_~\"`, footnotes `[^1]`, link definitions, HTML entities, RTL override, zero-width space, NUL, ESC; bad currency and unit | Only letters, digits, space and `. , - ' & /` are kept; currency must be 3 letters; unit must be g, ml or pc; case, list, shops and home pages carry none of it | pass |
| LongStrings | 81-byte product, 42-byte Malayalam shop, 60-byte city, 180 KB of stripped characters | Byte-length caps; text that strips to nothing is refused; exactly 80 bytes accepted | pass |
| LookalikeNames | Shop "Zеpto" with a Cyrillic е, and a shop named only U+3164 (invisible) | Stored as a separate shop; pages still render | known limit: look-alike and blank-looking names are accepted |
| SybilFiling | One actor files 20 cases against "Victim Mart" from 20 addresses | Each filing costs gas and storage; the filer address is shown on every case | known limit |

## Pages (render.gno, shelf.gno)

| Test | What it tries | Expected defence | Result |
|---|---|---|---|
| RenderCraftedPaths | `case/abc`, `case/-1`, `case/0`, `case/999999`, 20-digit ids, `case/1/../2`, `cases?page=` negative, text and overflowing values, weigh with MaxInt64 / MinInt64 sizes, prices at the caps, same sizes, bad unit; shelf with 9 packs, empty lists, non-numeric sizes and prices, zero price, sizes above the cap | No panic; not-found pages where expected; "At most 8 packs", "must be a whole number", "Cannot judge" | pass |
| ShelfBacktickInjection | `shelf?sizes=` with a backtick, then `[click](https://evil.example)` | Size or price echoed safely | **known bug**: the backtick closes the code span and a link appears on the realm's page |
| QueryNewlineInForm | `%0A` newlines and `</gno-form>` in weigh and shelf query values | `<` `>` `"` escaped; gnoweb reads every line up to `</gno-form>` as part of the form, so nothing leaves it | pass |
| ShelfCurrencyAndUnit | `cur=<script>`, `cur=AB\nC`, `cur=)](x`, RTL characters, `unit="><script>`, HTML in a size | Currency must be 3 capital letters; unit checked; form values HTML-escaped | pass (see note 3) |

## Rule package (unitprice)

| Test | What it tries | Expected defence | Result |
|---|---|---|---|
| JudgeOverflowAtLimits | Sizes and prices at MaxSize and MaxPrice, including the largest possible trap | Largest product is 1e18, below int64; verdicts and basis points exact | pass |
| JudgeAboveLimits | Size, price or MRP one over the cap, MaxInt64, a square just over int64 | ErrLimit, in either argument order | pass |
| JudgeZeroNegative | Size 0, -1, MinInt64; price 0, -1, MinInt64; MRP -1; empty, `kg`, `G`, `g ` units; mixed units | ErrSize, ErrPrice, ErrUnit | pass |
| JudgeDuplicateSizes | Two packs of the same size | ErrSize | pass |
| ParseMoneyTricks | `-1`, `+1`, `1e9`, `0x10`, `1.2.3`, fullwidth and Arabic digits, NUL, `1_000`, `$5`, 11 digits, one paisa over the cap, MaxInt64 as money | Error; `0` parses but Judge refuses a zero price | pass |
| TextHelpers | FormatMoney, PercentText, PerUnitText with 0, -1, caps, MaxInt64, unknown unit | No panic | pass |

## Summary

33 attacks: 26 pass, 5 known limits, 2 known bugs.

## Known bugs

1. **A later funder pays earlier funders** (`gno/r/tharaasu/bounty.gno:107`,
   `share := f.Amount * c.Bounty / c.Pool`). `Pool` counts every deposit not
   yet reclaimed, including deposits already spent on rewards. If A funds
   1 GNOT, the filer pays it all out, and B then funds 1 GNOT, A can reclaim
   0.5 GNOT of B's money. Fix: vault shares. On Fund, mint
   `amt * totalShares / Bounty` shares (or `amt` when `Bounty == 0` or
   `totalShares == 0`, and in the `Bounty == 0` case zero the old shares first);
   on Reclaim pay `shares * Bounty / totalShares` and subtract the shares.
2. **Link injection in the shelf error message** (`gno/r/tharaasu/shelf.gno:115`
   and `:119`). The raw size or price is put inside backticks. `chart.Escape`
   escapes `& < > "` but not the backtick, so a crafted link to
   `:shelf?sizes=...` shows the attacker's link on the realm's own page. Fix:
   do not echo the value (say "Size 3 must be a whole number"), or strip
   backticks and newlines before echoing.

## Notes

1. On chain a panicking call reverts all its writes, so every "refused" above
   leaves state unchanged.
2. `Reward` subtracts the amount from the bounty (`bounty.gno:83`) before it
   checks the 100-payment cap (`:84`). The panic reverts it on chain, so no coins
   are at risk, but in `gno test` (which does not roll back) the refused 101st
   reward leaves the bounty 1 ugnot lower. Moving the cap check above the
   subtraction removes the oddity.
3. The shelf page refuses a lower-case currency (`cur=usd`, `shelf.gno:22`)
   while `File` accepts it and upper-cases it. Safe, but inconsistent.
4. gnoweb does not turn bare domains into links (no Linkify extension), so a
   name such as `www.evil.example` stays plain text.
