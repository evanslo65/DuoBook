"""Independent checks of example amounts in whole units unless explicitly scaled."""
from fractions import Fraction


def check(label, actual, expected):
    if actual != expected:
        raise ValueError(f"{label}: {actual} != {expected}")
    print(f"PASS {label}")


bank = 100000 + 80000 - 20000 - 5000 - 30000 + 50000 - 2000 - 5500
cash = 10000 - 3000 + 5000
debt = (4000 - 2000) + (50000 - 5000)
expenses = 3000 + 20000 + 4000 + 500
earnings = 80000 - expenses
assets = bank + cash + 30000
check("A balances", (bank, cash, debt, expenses, earnings, assets),
      (167500, 12000, 47000, 27500, 52500, 209500))
check("A equation", assets - debt, 110000 + earnings)
check("A trial balance", assets + expenses, debt + 110000 + 80000)
flows = (80000 - 3000 - 20000 - 2000 - 500, -30000, 50000 - 5000)
check("A activities", flows, (54500, -30000, 45000))
check("A cash", 110000 + sum(flows), bank + cash)
check("Q311 opening", 9410000 - 4530000, 4880000)
check("Q326 allocation", [6000 * Fraction(x, 10000) for x in (7000, 3000)], [4200, 1800])
check("Q331 minor unit conservation", sum([3166667, 3166667, 3166666]), 9500000)
check("Q334 FX", (1000 * (32 - 30), 1000 * (33 - 30) - 2000), (2000, 1000))
check("Q335 attribution", 100 * 10 * 30 + 100 * 110 * 2, 352000 - 300000)
check("Q62 gain", 60000 - 80 - 60 - 50070, 9790)
