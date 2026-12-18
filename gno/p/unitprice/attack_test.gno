package unitprice

// Attack suite for the pure rule. See docs/ATTACKS.md.

import (
	"strings"
	"testing"
)

const minInt64 = -9_223_372_036_854_775_807 - 1

// At the limits every product in Judge stays inside int64: the largest is
// price * size * 10000 = 1e9 * 1e5 * 1e4 = 1e18 < 9.22e18. A wrapped product
// would turn negative and flip the verdict.
func TestAttack_JudgeOverflowAtLimits(t *testing.T) {
	if p := int64(MaxPrice) * MaxSize * 10000; p <= 0 || p/10000/MaxSize != MaxPrice {
		t.Fatalf("limit product wraps: %d", p)
	}
	cases := []struct {
		a, b  Pack
		kind  string
		extra int64
	}{
		// Small pack nearly free, big pack at the price cap: the worst trap possible.
		{Pack{1, Gram, 1, 0}, Pack{MaxSize, Gram, MaxPrice, 0}, Trap, 1e13/1e5*1 - 10000},
		{Pack{MaxSize - 1, Gram, 1, 0}, Pack{MaxSize, Gram, MaxPrice, 0}, Trap, int64(MaxPrice)*(MaxSize-1)*10000/MaxSize - 10000},
		// Big pack at one minor unit: always fair.
		{Pack{1, Gram, MaxPrice, MaxPrice}, Pack{MaxSize, Gram, 1, 1}, Fair, 0},
		// Same per-unit price at the caps: fair, not a trap.
		{Pack{MaxSize / 2, Gram, MaxPrice / 2, 0}, Pack{MaxSize, Gram, MaxPrice, 0}, Fair, 0},
		// MRP at the cap.
		{Pack{1, Gram, 1, MaxPrice}, Pack{MaxSize, Gram, MaxPrice, MaxPrice}, Promo, 1e13/1e5 - 10000},
	}
	for i, c := range cases {
		v, err := Judge(c.a, c.b)
		if err != nil || v.Kind != c.kind || v.ExtraBps != c.extra || v.ExtraBps < 0 {
			t.Fatalf("case %d: %+v %v, want %s %d", i, v, err, c.kind, c.extra)
		}
	}
}

func TestAttack_JudgeAboveLimits(t *testing.T) {
	ok := Pack{10, Gram, 100, 0}
	for _, p := range []Pack{
		{MaxSize + 1, Gram, 100, 0},
		{10, Gram, MaxPrice + 1, 0},
		{10, Gram, 100, MaxPrice + 1},
		{9_223_372_036_854_775_807, Gram, 100, 0},
		{10, Gram, 9_223_372_036_854_775_807, 0},
		{3_037_000_500, Gram, 3_037_000_500, 0}, // square just over int64
	} {
		if _, err := Judge(ok, p); err != ErrLimit {
			t.Fatalf("%+v: got %v, want ErrLimit", p, err)
		}
		if _, err := Judge(p, ok); err != ErrLimit {
			t.Fatalf("%+v reversed: got %v, want ErrLimit", p, err)
		}
	}
}

func TestAttack_JudgeZeroNegative(t *testing.T) {
	ok := Pack{10, Gram, 100, 0}
	for want, ps := range map[error][]Pack{
		ErrSize:  {{0, Gram, 100, 0}, {-1, Gram, 100, 0}, {minInt64, Gram, 100, 0}},
		ErrPrice: {{20, Gram, 0, 0}, {20, Gram, -1, 0}, {20, Gram, minInt64, 0}, {20, Gram, 100, -1}, {20, Gram, 100, minInt64}},
		ErrUnit:  {{20, "", 100, 0}, {20, "kg", 100, 0}, {20, "G", 100, 0}, {20, "g ", 100, 0}},
	} {
		for _, p := range ps {
			if _, err := Judge(ok, p); err != want {
				t.Fatalf("%+v: got %v, want %v", p, err, want)
			}
			if _, err := Judge(p, ok); err != want {
				t.Fatalf("%+v reversed: got %v, want %v", p, err, want)
			}
		}
	}
	// Mixed units with valid packs.
	if _, err := Judge(Pack{10, Gram, 1, 0}, Pack{20, Millilitre, 1, 0}); err != ErrUnit {
		t.Fatalf("mixed units: %v", err)
	}
}

func TestAttack_JudgeDuplicateSizes(t *testing.T) {
	for _, n := range []int64{1, 500, MaxSize} {
		if _, err := Judge(Pack{n, Gram, 1, 0}, Pack{n, Gram, 2, 0}); err != ErrSize {
			t.Fatalf("size %d twice: %v", n, err)
		}
	}
}

func TestAttack_ParseMoneyTricks(t *testing.T) {
	bad := []string{
		"", " ", "-1", "+1", "1e9", "0x10", "1.2.3", "1.234", ".5", "NaN", "Inf",
		"１２", "٣", "1\x00", "1 2", "1_000", "$5", "5$", "--1",
		"99999999999",    // 11 whole digits
		"10000000.01",    // one paisa over MaxPrice
		"9999999999.99",  // over MaxPrice
		"92233720368547758.07",
	}
	for _, s := range bad {
		if v, err := ParseMoney(s); err == nil {
			t.Fatalf("ParseMoney(%q) = %d, want an error", s, v)
		}
	}
	good := map[string]int64{
		"0": 0, "1.": 100, "1,299.00": 129900, " 45.5 ": 4550, "1,,0": 1000,
		"10000000": MaxPrice, "0000000001": 100,
	}
	for s, want := range good {
		if v, err := ParseMoney(s); err != nil || v != want {
			t.Fatalf("ParseMoney(%q) = %d %v, want %d", s, v, err, want)
		}
	}
	// "0" parses, but Judge refuses a zero price, so it cannot be filed.
	if _, err := Judge(Pack{1, Gram, 0, 0}, Pack{2, Gram, 1, 0}); err != ErrPrice {
		t.Fatalf("zero price judged")
	}
}

// Text helpers never see out-of-range values from the realm (prices and
// basis points are validated first); they must still not panic.
func TestAttack_TextHelpers(t *testing.T) {
	func() {
		defer func() {
			if r := recover(); r != nil {
				t.Fatalf("helper panicked: %v", r)
			}
		}()
		for _, v := range []int64{0, 1, -1, MaxPrice, 9_223_372_036_854_775_807} {
			FormatMoney(v, "₹")
			PercentText(v)
		}
		PerUnitText(Pack{MaxSize, Gram, MaxPrice, 0}, "₹")
		PerUnitText(Pack{1, Piece, MaxPrice, 0}, "₹")
	}()
	if s := FormatMoney(MaxPrice, "₹"); s != "₹10000000" {
		t.Fatalf("FormatMoney: %s", s)
	}
	if strings.Contains(PerUnitText(Pack{1, "bogus", 100, 0}, "$"), "<") {
		t.Fatalf("unit label")
	}
}
