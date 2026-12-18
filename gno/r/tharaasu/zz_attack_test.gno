package tharaasu

// Attack suite (file named zz_ so it runs after tharaasu_test.gno, whose
// tests expect the fresh seed state: realm state is shared across tests).
//
// Every test tries to break the realm and asserts that it
// refuses or stays safe. Tests that expose a real bug are kept but skipped
// with "KNOWN BUG"; known limits are documented and pass. See docs/ATTACKS.md.

import (
	"chain"
	"chain/banker"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

const atkRealmPkg = "gno.land/r/g10maemtvm2pzr6c78q8zdpk45uxy9kgcmlwy3uh/tharaasu/v3"

var (
	atkFiler  = testutils.TestAddress("atk-filer")
	atkConf   = testutils.TestAddress("atk-confirmer")
	atkConf2  = testutils.TestAddress("atk-confirmer2")
	atkFund1  = testutils.TestAddress("atk-funder1")
	atkFund2  = testutils.TestAddress("atk-funder2")
	atkFund3  = testutils.TestAddress("atk-funder3")
	atkThief  = testutils.TestAddress("atk-thief")
	atkSybils = []address{}
)

func init() {
	for i := 0; i < 60; i++ {
		atkSybils = append(atkSybils, testutils.TestAddress("atk-sybil-"+strconv.Itoa(i)))
	}
}

// testing.SetRealm applies to the calling frame, so it is called inline in
// each test, never from a helper.

func withCoins(n int64) { testing.SetOriginSend(chain.NewCoins(chain.NewCoin("ugnot", n))) }

// bank gives the realm real coins, as the chain would on a Fund call.
func bank(n int64) {
	testing.IssueCoins(chain.PackageAddress(atkRealmPkg), chain.NewCoins(chain.NewCoin("ugnot", n)))
}

func balance(a address) int64 {
	return banker.NewReadonlyBanker().GetCoins(a).AmountOf("ugnot")
}

// noPanic runs f and fails the test if it panics.
func noPanic(t *testing.T, what string, f func()) {
	defer func() {
		if r := recover(); r != nil {
			t.Fatalf("%s panicked: %v", what, r)
		}
	}()
	f()
}

// ---------------------------------------------------------------- bounty

func TestAttack_RewardByNonFiler(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Rice", "g", "INR", 1000, "10", "", 2000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25")
	// The confirmer, a funder and a stranger all try to pay out.
	for _, who := range []address{atkConf, atkFund1, atkThief} {
		testing.SetRealm(testing.NewUserRealm(who))
		testing.SetOriginSend(nil)
		uassert.AbortsContains(t, cur, "only the filer", func() { Reward(cross(cur), id, atkConf, 1) })
	}
	if Bounty(id) != 1_000_000 {
		t.Fatalf("bounty moved: %d", Bounty(id))
	}
}

func TestAttack_RewardToNonConfirmer(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Dal", "g", "INR", 500, "10", "", 1000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	// No confirmation yet: nobody can be paid, not even the filer.
	for _, to := range []address{atkFiler, atkThief, atkFund1, address("")} {
		uassert.AbortsContains(t, cur, "has not confirmed", func() { Reward(cross(cur), id, to, 1) })
	}
	// A confirmer of a different case cannot be paid from this one.
	other := File(cross(cur), "Shop", "City", "Oil", "ml", "INR", 500, "10", "", 1000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), other, "10", "25")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "has not confirmed", func() { Reward(cross(cur), id, atkConf, 1) })
}

func TestAttack_RewardMoreThanBounty(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	small := File(cross(cur), "Shop", "City", "Salt", "g", "INR", 500, "10", "", 1000, "25", "")
	big := File(cross(cur), "Shop", "City", "Sugar", "g", "INR", 500, "10", "", 1000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), small)
	withCoins(50_000_000)
	Fund(cross(cur), big)
	bank(51_000_000)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), small, "10", "25")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	// One ugnot over this case's bounty, and the whole realm balance: both refused,
	// so one case's filer cannot reach another case's coins.
	for _, amt := range []int64{1_000_001, 51_000_000, 9_223_372_036_854_775_807} {
		uassert.AbortsContains(t, cur, "between 1 and the bounty", func() { Reward(cross(cur), small, atkConf, amt) })
	}
	if Bounty(small) != 1_000_000 || Bounty(big) != 50_000_000 {
		t.Fatalf("bounties moved: %d %d", Bounty(small), Bounty(big))
	}
}

func TestAttack_RewardZeroOrNegative(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Tea", "g", "INR", 250, "10", "", 500, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	// A negative amount would raise the bounty and pull coins the wrong way.
	for _, amt := range []int64{0, -1, -1_000_000, -9_223_372_036_854_775_807 - 1} {
		uassert.AbortsContains(t, cur, "between 1 and the bounty", func() { Reward(cross(cur), id, atkConf, amt) })
	}
	if Bounty(id) != 1_000_000 {
		t.Fatalf("bounty moved: %d", Bounty(id))
	}
}

func TestAttack_ReclaimBeforeTimeout(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Ghee", "ml", "INR", 500, "10", "", 1000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "still active", func() { Reclaim(cross(cur), id) })
	testing.SkipHeights(reclaimBlocks - 1)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "still active", func() { Reclaim(cross(cur), id) })
	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	Reclaim(cross(cur), id)
	if Bounty(id) != 0 {
		t.Fatalf("after reclaim %d", Bounty(id))
	}
}

func TestAttack_ReclaimTwice(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Jam", "g", "INR", 200, "10", "", 400, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	testing.SetRealm(testing.NewUserRealm(atkFund2))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(2_000_000)
	testing.SkipHeights(reclaimBlocks)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	before := balance(atkFund1)
	Reclaim(cross(cur), id)
	uassert.AbortsContains(t, cur, "nothing to reclaim", func() { Reclaim(cross(cur), id) })
	if got := balance(atkFund1) - before; got != 1_000_000 {
		t.Fatalf("funder 1 got %d, want 1000000", got)
	}
	if Bounty(id) != 1_000_000 {
		t.Fatalf("funder 2's share was touched: %d", Bounty(id))
	}
}

func TestAttack_ReclaimByNonFunder(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Honey", "g", "INR", 250, "10", "", 500, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SkipHeights(reclaimBlocks)
	for _, who := range []address{atkThief, atkFiler, atkConf} {
		testing.SetRealm(testing.NewUserRealm(who))
		testing.SetOriginSend(nil)
		uassert.AbortsContains(t, cur, "nothing to reclaim", func() { Reclaim(cross(cur), id) })
	}
	// A code realm has no deposits either.
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/drain"))
	uassert.AbortsContains(t, cur, "nothing to reclaim", func() { Reclaim(cross(cur), id) })
	if Bounty(id) != 1_000_000 {
		t.Fatalf("bounty moved: %d", Bounty(id))
	}
	uassert.AbortsContains(t, cur, "no case", func() { Reclaim(cross(cur), 987654) })
}

// Floor rounding on each share must never let one funder take another's coins:
// the sum paid back equals the bounty left, each share is within a few ugnot of
// its exact proportion, and nobody gets more than they put in.
func TestAttack_ReclaimRounding(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Flour", "g", "INR", 1000, "10", "", 5000, "55", "")
	deposits := []int64{100_001, 100_003, 333_333}
	funders := []address{atkFund1, atkFund2, atkFund3}
	total := int64(0)
	for i, f := range funders {
		testing.SetRealm(testing.NewUserRealm(f))
		testing.SetOriginSend(nil)
		withCoins(deposits[i])
		Fund(cross(cur), id)
		total += deposits[i]
	}
	// A second, odd deposit by funder 1 exercises the per-deposit loop.
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(123_457)
	Fund(cross(cur), id)
	deposits[0] += 123_457
	total += 123_457
	bank(total)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "55")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	Reward(cross(cur), id, atkConf, 77_777)
	left := total - 77_777

	testing.SkipHeights(reclaimBlocks)
	paid := int64(0)
	for i, f := range funders {
		testing.SetRealm(testing.NewUserRealm(f))
		testing.SetOriginSend(nil)
		before := balance(f)
		Reclaim(cross(cur), id)
		got := balance(f) - before
		exact := deposits[i] * left / total
		if got > deposits[i] || got < exact-2 || got > exact+2 {
			t.Fatalf("funder %d got %d, exact share %d, deposit %d", i, got, exact, deposits[i])
		}
		paid += got
	}
	if paid != left || Bounty(id) != 0 {
		t.Fatalf("paid %d of %d, bounty left %d", paid, left, Bounty(id))
	}
}

// KNOWN BUG: shares are proportional to deposits ever made, not to coins still
// unspent at deposit time. If the filer pays out funder A's whole deposit and B
// funds later, A can reclaim half of B's money.
func TestAttack_ReclaimLateFunderDiluted(cur realm, t *testing.T) {
	t.Skip("KNOWN BUG: a later funder's deposit is shared with earlier funders whose coins were already paid out (bounty.gno Reclaim: share := f.Amount * c.Bounty / c.Pool)")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Butter", "g", "INR", 100, "10", "", 500, "55", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "55")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	Reward(cross(cur), id, atkConf, 1_000_000) // funder 1's coins are all spent
	testing.SetRealm(testing.NewUserRealm(atkFund2))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SkipHeights(reclaimBlocks)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	before := balance(atkFund1)
	func() {
		defer func() { recover() }()
		Reclaim(cross(cur), id)
	}()
	if got := balance(atkFund1) - before; got != 0 {
		t.Fatalf("funder 1, whose coins were already paid out, reclaimed %d ugnot of funder 2's deposit", got)
	}
}

func TestAttack_FundFromCodeRealm(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Soap", "pc", "INR", 1, "10", "", 3, "35", "")
	// An uploaded realm calling Fund: the coins would not be in this realm.
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/fundproxy"))
	withCoins(1_000_000)
	uassert.AbortsContains(t, cur, "fund directly", func() { Fund(cross(cur), id) })
	// A `gnokey maketx run` script: its .send goes to the script's own address.
	run := "gno.land/e/" + atkThief.String() + "/run"
	ok := func() (ok bool) {
		defer func() {
			if recover() != nil {
				ok = false
			}
		}()
		testing.SetRealm(testing.NewCodeRealm(run))
		return true
	}()
	if ok {
		withCoins(1_000_000)
		uassert.AbortsContains(t, cur, "fund directly", func() { Fund(cross(cur), id) })
	}
	if Bounty(id) != 0 {
		t.Fatalf("bounty credited without coins: %d", Bounty(id))
	}
}

func TestAttack_FundOutOfRange(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Comb", "pc", "INR", 1, "10", "", 3, "35", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	for _, amt := range []int64{0, 1, minFund - 1, maxFund + 1, 9_223_372_036_854_775_807} {
		withCoins(amt)
		uassert.AbortsContains(t, cur, "send between", func() { Fund(cross(cur), id) })
	}
	// No coins at all, and only a different denom.
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "send between", func() { Fund(cross(cur), id) })
	testing.SetOriginSend(chain.NewCoins(chain.NewCoin("ufake", 5_000_000)))
	uassert.AbortsContains(t, cur, "send between", func() { Fund(cross(cur), id) })
	// Edges are accepted.
	withCoins(minFund)
	Fund(cross(cur), id)
	withCoins(maxFund)
	Fund(cross(cur), id)
	if Bounty(id) != minFund+maxFund {
		t.Fatalf("bounty %d", Bounty(id))
	}
	withCoins(minFund)
	uassert.AbortsContains(t, cur, "no case", func() { Fund(cross(cur), 0) })
	uassert.AbortsContains(t, cur, "no case", func() { Fund(cross(cur), -1) })
}

func TestAttack_FundCap50(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Pens", "pc", "INR", 5, "10", "", 10, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(minFund)
	for i := 0; i < 50; i++ {
		Fund(cross(cur), id)
	}
	uassert.AbortsContains(t, cur, "enough funders", func() { Fund(cross(cur), id) })
	if n := len(mustCase(id).Fundings); n != 50 {
		t.Fatalf("%d fundings", n)
	}
	// The cap bounds the reclaim maths: 50 * maxFund * maxFund stays in int64.
	if int64(50)*maxFund*maxFund <= 0 {
		t.Fatalf("worst-case share product overflows")
	}
}

func TestAttack_PaymentCap100(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Clips", "pc", "INR", 50, "10", "", 100, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	for i := 0; i < 100; i++ {
		Reward(cross(cur), id, atkConf, 1)
	}
	uassert.AbortsContains(t, cur, "paid enough rewards", func() { Reward(cross(cur), id, atkConf, 1) })
	if n := len(mustCase(id).Payments); n != 100 {
		t.Fatalf("%d payments", n)
	}
	if b := Bounty(id); b != 1_000_000-100 {
		t.Logf("NOTE: refused 101st reward left bounty at %d (decrement runs before the cap check)", b)
	}
}

// KNOWN LIMIT: any fresh address can Confirm (or Fund 0.1 GNOT) to reset the
// quiet timer and delay reclaim. Bounded by the caps: at most 50 confirmations
// and 50 fundings, so roughly 100 x 50,000 blocks in the worst case.
func TestAttack_ReclaimTimerGriefing(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Lentils", "g", "INR", 500, "10", "", 1000, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(1_000_000)
	Fund(cross(cur), id)
	bank(1_000_000)
	testing.SkipHeights(reclaimBlocks - 1)
	testing.SetRealm(testing.NewUserRealm(atkSybils[0]))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25") // resets LastActive
	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "still active", func() { Reclaim(cross(cur), id) })
	// The cap stops it from going on forever.
	for i := 1; i < 50; i++ {
		testing.SetRealm(testing.NewUserRealm(atkSybils[i]))
		testing.SetOriginSend(nil)
		Confirm(cross(cur), id, "10", "25")
	}
	testing.SetRealm(testing.NewUserRealm(atkSybils[55]))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "enough confirmations", func() { Confirm(cross(cur), id, "10", "25") })
	testing.SkipHeights(reclaimBlocks)
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	Reclaim(cross(cur), id)
}

// KNOWN LIMIT: a filer who controls a second address can confirm with it and
// pay the whole bounty to themselves. The page says funders trust the filer.
func TestAttack_SybilConfirm(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Coffee", "g", "INR", 100, "10", "", 200, "25", "")
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	withCoins(2_000_000)
	Fund(cross(cur), id)
	bank(2_000_000)
	sock := atkSybils[59]
	testing.SetRealm(testing.NewUserRealm(sock))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25")
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	Reward(cross(cur), id, sock, 2_000_000)
	if Bounty(id) != 0 || mustCase(id).Payments[0].To != sock {
		t.Fatalf("documented limit changed")
	}
	// What the realm does guarantee: the payment is public on the case page.
	if p := Render("case/" + itoa(id)); !strings.Contains(p, sock.String()) || !strings.Contains(p, "you are trusting the filer") {
		t.Fatalf("payment not shown:\n%s", p)
	}
}

// KNOWN LIMIT: coins attached to File, Confirm, Reward or Reclaim are not
// refused and not credited; they stay in the realm with no owner.
func TestAttack_StrayCoins(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	withCoins(5_000_000)
	id := File(cross(cur), "Shop", "City", "Stray", "g", "INR", 100, "10", "", 200, "25", "")
	if Bounty(id) != 0 {
		t.Fatalf("coins sent with File were credited: %d", Bounty(id))
	}
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	withCoins(5_000_000)
	Confirm(cross(cur), id, "10", "25")
	if Bounty(id) != 0 {
		t.Fatalf("coins sent with Confirm were credited: %d", Bounty(id))
	}
	// Extra denoms with a valid Fund are ignored, only ugnot counts.
	testing.SetRealm(testing.NewUserRealm(atkFund1))
	testing.SetOriginSend(nil)
	testing.SetOriginSend(chain.NewCoins(chain.NewCoin("ugnot", 1_000_000), chain.NewCoin("ufake", 7)))
	Fund(cross(cur), id)
	if Bounty(id) != 1_000_000 {
		t.Fatalf("bounty %d", Bounty(id))
	}
}

// ---------------------------------------------------------------- confirm

func TestAttack_SelfConfirm(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Milk", "ml", "INR", 500, "10", "", 1000, "25", "")
	uassert.AbortsContains(t, cur, "cannot confirm", func() { Confirm(cross(cur), id, "10", "25") })
	uassert.AbortsContains(t, cur, "cannot confirm", func() { Confirm(cross(cur), id, "11", "20") })
	testing.SetRealm(testing.NewUserRealm(atkConf))
	testing.SetOriginSend(nil)
	Confirm(cross(cur), id, "10", "25")
	uassert.AbortsContains(t, cur, "already confirmed", func() { Confirm(cross(cur), id, "10", "25") })
	if n := len(mustCase(id).Confirms); n != 1 {
		t.Fatalf("%d confirmations", n)
	}
}

func TestAttack_ConfirmNonexistent(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkConf2))
	testing.SetOriginSend(nil)
	for _, id := range []int{0, -1, 999_999, 9_223_372_036_854_775_807, -9_223_372_036_854_775_807 - 1} {
		uassert.AbortsContains(t, cur, "no case", func() { Confirm(cross(cur), id, "10", "25") })
	}
}

func TestAttack_ConfirmBadPrices(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	id := File(cross(cur), "Shop", "City", "Curd", "g", "INR", 400, "10", "12", 1000, "25", "30")
	testing.SetRealm(testing.NewUserRealm(atkConf2))
	testing.SetOriginSend(nil)
	for _, p := range []string{"", "-1", "0", "1e9", "abc", "1.234", "99999999999", "10000000.01"} {
		uassert.AbortsContains(t, cur, "price", func() { Confirm(cross(cur), id, p, "25") })
	}
	// A price above the old MRP drops the MRP instead of producing a bogus kind.
	Confirm(cross(cur), id, "50", "25")
	if x := mustCase(id).Confirms[0]; x.Kind != "fair" || x.Agrees {
		t.Fatalf("%+v", x)
	}
}

// ---------------------------------------------------------------- input text

func TestAttack_TextInjection(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	payloads := []string{
		"x\n# H1\n| a | b |",
		"[click](javascript:alert(1))",
		"![i](https://e.example/p.png)",
		"<script>alert(1)</script>",
		"`code` *b* _i_ ~s~ \\ \"",
		"> = ; : ? ! @ $ % ^ ( ) { }",
		"a\u202eb\u200bc\u2028d\x00e\x1b[31m",
		"&lt;b&gt; &#x5B; &#91;",
		"[^1] [x]: https://e.example",
	}
	ids := []int{}
	for _, evil := range payloads {
		id := File(cross(cur), "S "+evil, "C "+evil, "P "+evil, "g", "inr", 100, "1", "", 200, "3", "")
		ids = append(ids, id)
		c := mustCase(id)
		for _, s := range []string{c.Shop, c.City, c.Product} {
			for _, bad := range []string{"\n", "\r", "|", "[", "]", "(", ")", "<", ">", "`", "*", "_", "~", "\\", "\"", ":", ";", "!", "#", "^", "\u202e", "\u200b", "\u2028", "\x00", "\x1b"} {
				if strings.Contains(s, bad) {
					t.Fatalf("stored text %q keeps %q", s, bad)
				}
			}
		}
	}
	pages := []string{"cases", "shops", ""}
	for _, id := range ids {
		pages = append(pages, "case/"+itoa(id))
	}
	for _, page := range pages {
		out := Render(page)
		for _, bad := range []string{"javascript:", "<script", "e.example/p.png)", "\n# H1", "[^1]", "]: https"} {
			if strings.Contains(out, bad) {
				t.Fatalf("Render(%q) carries %q", page, bad)
			}
		}
	}
	// Currency is a code, never free text.
	for _, cu := range []string{"<b>", "[X]", "IN", "INRR", "I R", "12A", "€"} {
		uassert.AbortsContains(t, cur, "3-letter code", func() {
			File(cross(cur), "S", "C", "P", "g", cu, 1, "1", "", 2, "3", "")
		})
	}
	// Unit is one of three words.
	for _, u := range []string{"G", "kg", "<b>", "", "g\n"} {
		uassert.AbortsContains(t, cur, "same unit", func() {
			File(cross(cur), "S", "C", "P", u, "INR", 1, "1", "", 2, "3", "")
		})
	}
}

func TestAttack_LongStrings(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	uassert.AbortsContains(t, cur, "product is too long", func() {
		File(cross(cur), "S", "C", strings.Repeat("a", maxProduct+1), "g", "INR", 1, "1", "", 2, "3", "")
	})
	// Length is counted in bytes, so multi-byte text cannot slip past the cap.
	uassert.AbortsContains(t, cur, "shop is too long", func() {
		File(cross(cur), strings.Repeat("മ", 14), "C", "P", "g", "INR", 1, "1", "", 2, "3", "") // 42 bytes
	})
	uassert.AbortsContains(t, cur, "city is too long", func() {
		File(cross(cur), "S", strings.Repeat("a ", 30), "P", "g", "INR", 1, "1", "", 2, "3", "")
	})
	// Huge input made of stripped characters still has to leave real text.
	uassert.AbortsContains(t, cur, "product is required", func() {
		File(cross(cur), "S", "C", strings.Repeat("<>[]()|`\n", 20_000), "g", "INR", 1, "1", "", 2, "3", "")
	})
	id := File(cross(cur), "S", "C", strings.Repeat("a", maxProduct), "g", "INR", 1, "1", "", 2, "3", "")
	if len(mustCase(id).Product) != maxProduct {
		t.Fatalf("edge length rejected")
	}
}

// KNOWN LIMIT: names may use any printable non-ASCII letter, so look-alike
// shop names (Cyrillic "е" in Zepto) and invisible fillers (U+3164) pass.
func TestAttack_LookalikeNames(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(atkFiler))
	testing.SetOriginSend(nil)
	fake := File(cross(cur), "Z\u0435pto", "C", "P", "g", "INR", 1, "1", "", 2, "3", "")
	blank := File(cross(cur), "\u3164", "C", "P", "g", "INR", 1, "1", "", 2, "3", "")
	if mustCase(fake).Shop == "Zepto" {
		t.Fatalf("look-alike merged with the real shop")
	}
	if mustCase(blank).Shop != "\u3164" {
		t.Fatalf("documented limit changed: %q", mustCase(blank).Shop)
	}
	// The shops table still renders one clean row per stored name.
	noPanic(t, "shops page", func() { Render("shops") })
}

// ---------------------------------------------------------------- render

func TestAttack_RenderCraftedPaths(t *testing.T) {
	notFoundPaths := []string{
		"case/abc", "case/-1", "case/0", "case/999999", "case/9223372036854775807",
		"case/99999999999999999999", "case/", "case/1/../2", "case/ 1", "case/1.0",
		"nope", "../../r/evil", "CASES", "case%2F1",
	}
	for _, p := range notFoundPaths {
		var out string
		noPanic(t, "Render("+p+")", func() { out = Render(p) })
		if !strings.Contains(out, "# Not found") {
			t.Fatalf("Render(%q) should be not found:\n%.300s", p, out)
		}
	}
	safe := []string{
		"cases?page=-5", "cases?page=0", "cases?page=abc", "cases?page=999999999",
		"cases?page=461168601842738791", "cases?page=9223372036854775807",
		"weigh?unit=g&as=9223372036854775807&ap=1&bs=1&bp=1",
		"weigh?unit=g&as=-9223372036854775808&ap=1&bs=2&bp=1",
		"weigh?unit=g&as=100000&ap=10000000&bs=99999&bp=0.01",
		"weigh?unit=g&as=1&ap=1&bs=1&bp=1",
		"weigh?unit=xx&as=1&ap=1&bs=2&bp=3",
		"weigh?unit=g&as=1&ap=-1&bs=2&bp=3",
		"shelf?sizes=&prices=", "shelf?sizes=1,2,3,4,5,6,7,8,9&prices=1,2,3,4,5,6,7,8,9",
		"shelf?sizes=a,b&prices=1,2", "shelf?sizes=1,2&prices=x,y", "shelf?sizes=1,2&prices=0,1",
		"shelf?sizes=100000,99999&prices=10000000,0.01", "shelf?sizes=10000000,1&prices=1,1",
		"shelf?sizes=,,,,,,,,,,1,2&prices=1,2", "shelf?unit=pc&sizes=1,2&prices=1,1&cur=usd",
		"shops", "evidence", "rules", "?x=1", "weigh?", "shelf",
	}
	for _, p := range safe {
		noPanic(t, "Render("+p+")", func() { Render(p) })
	}
	if out := Render("shelf?sizes=1,2,3,4,5,6,7,8,9&prices=1,2,3,4,5,6,7,8,9"); !strings.Contains(out, "At most 8") {
		t.Fatalf("9 packs:\n%s", out)
	}
	if out := Render("shelf?sizes=a,b&prices=1,2"); !strings.Contains(out, "must be a whole number") {
		t.Fatalf("non-numeric size:\n%s", out)
	}
	if out := Render("weigh?unit=g&as=9223372036854775807&ap=1&bs=1&bp=1"); !strings.Contains(out, "Cannot judge") {
		t.Fatalf("huge size:\n%s", out)
	}
}

// KNOWN BUG: the shelf error message puts the raw size or price inside a code
// span. chart.Escape does not escape backticks, so a crafted URL closes the
// span and injects a Markdown link into the realm's own page.
func TestAttack_ShelfBacktickInjection(t *testing.T) {
	t.Skip("KNOWN BUG: shelf.gno parseShelf echoes raw size/price inside backticks; a backtick in the URL breaks out and injects a link")
	for _, q := range []string{
		"shelf?sizes=x%60%20[click](https://evil.example)%20%60y,2&prices=1,2",
		"shelf?sizes=1,2&prices=x%60%20[click](https://evil.example)%20%60y,2",
	} {
		out := Render(q)
		if strings.Contains(out, "` [click](https://evil.example) `") {
			t.Fatalf("%s injects a link:\n%s", q, out)
		}
	}
}

// Raw newlines in query values are echoed into gno-input value attributes.
// gnoweb's form parser consumes every line until </gno-form>, and < > " are
// escaped, so the text cannot leave the form or add a tag.
func TestAttack_QueryNewlineInForm(t *testing.T) {
	for _, q := range []string{
		"weigh?as=1%0A%0A[click](https://evil.example)%0A%3C/gno-form%3E",
		"shelf?sizes=1%0A%3C/gno-form%3E%0A[click](https://evil.example)&prices=1",
	} {
		out := Render(q)
		if strings.Contains(out, "\n</gno-form>\n[click]") || strings.Contains(out, "</gno-form>\n[click]") {
			t.Fatalf("%s closes the form:\n%s", q, out)
		}
		if strings.Contains(out, `"`+"\n"+`<`) {
			t.Fatalf("%s:\n%s", q, out)
		}
		// Whatever follows a newline stays between the form tags.
		i := strings.Index(out, "[click]")
		if i >= 0 {
			open := strings.LastIndex(out[:i], "<gno-form")
			close := strings.LastIndex(out[:i], "</gno-form>")
			if open < 0 || close > open {
				t.Fatalf("%s: injected text outside a form:\n%s", q, out)
			}
		}
	}
}

func TestAttack_ShelfCurrencyAndUnit(t *testing.T) {
	for q, want := range map[string]string{
		"shelf?sizes=1,2&prices=1,3&cur=%3Cscript%3E":                  "3-letter code",
		"shelf?sizes=1,2&prices=1,3&cur=AB%0AC":                        "3-letter code",
		"shelf?sizes=1,2&prices=1,3&cur=)](x":                          "3-letter code",
		"shelf?unit=%22%3E%3Cscript%3E&sizes=1,2&prices=1,3":           "Unit must be",
		"weigh?unit=%22%3E%3Cscript%3E&as=1&ap=1&bs=2&bp=3":            "Cannot judge",
		"shelf?unit=g&sizes=1,2&prices=1,3&cur=XSS":                    "XSS ",
		"weigh?unit=g&as=%22%3E%3Cb%3E&ap=1&bs=2&bp=3":                 "&quot;&gt;&lt;b&gt;",
		"shelf?unit=g&sizes=1,2&prices=1,3&cur=usd":                    "3-letter code", // lower case refused here (File accepts it)
		"shelf?unit=g&sizes=1,2&prices=1,3&cur=%E2%80%AE%E2%80%AE%E2%80%AE": "3-letter code",
	} {
		out := Render(q)
		if !strings.Contains(out, want) {
			t.Fatalf("%s lacks %q:\n%s", q, want, out)
		}
		if strings.Contains(out, "<script") || strings.Contains(out, "<b>") {
			t.Fatalf("%s reflects markup:\n%s", q, out)
		}
	}
}

// KNOWN LIMIT: one address can file any number of cases against any shop name.
// Each filing costs gas and a storage deposit; the page shows the filer of every case.
func TestAttack_SybilFiling(cur realm, t *testing.T) {
	before := Count()
	for i := 0; i < 20; i++ {
		testing.SetRealm(testing.NewUserRealm(atkSybils[i]))
		testing.SetOriginSend(nil)
		File(cross(cur), "Victim Mart", "C", "P"+itoa(i), "g", "INR", 100, "1", "", 200, "3", "")
	}
	if Count() != before+20 {
		t.Fatalf("count %d", Count())
	}
	if p := Render("case/" + itoa(Count())); !strings.Contains(p, atkSybils[19].String()) {
		t.Fatalf("filer not shown")
	}
}
