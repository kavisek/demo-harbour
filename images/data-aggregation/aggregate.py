"""Create random sales and total them by region."""

import random
from collections import defaultdict

REGIONS = ["East", "North", "South", "West"]

# Each sale is a region and an amount in dollars.
sales = [(random.choice(REGIONS), random.randint(10, 500)) for _ in range(1000)]

totals = defaultdict(list)
for region, amount in sales:
    totals[region].append(amount)

print(f"{'REGION':<8}{'SALES':>8}{'TOTAL':>10}{'AVERAGE':>10}")
for region, amounts in sorted(totals.items()):
    total = sum(amounts)
    print(f"{region:<8}{len(amounts):>8}{total:>10,}{total / len(amounts):>10.2f}")

total = sum(amount for _, amount in sales)
print(f"{'All':<8}{len(sales):>8}{total:>10,}{total / len(sales):>10.2f}")
