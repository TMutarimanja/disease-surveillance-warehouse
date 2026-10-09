"""Download CDC NNDSS weekly notifiable-disease counts (MMWR years 2022-2025).

Source: data.cdc.gov dataset x9gk-5huc ("NNDSS Weekly Data").
Output: data/raw/nndss_weekly.csv (gitignored; rebuild with this script).
"""
import csv
import io
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

URL = "https://data.cdc.gov/resource/x9gk-5huc.csv"
OUT = Path(__file__).resolve().parent.parent / "data" / "raw" / "nndss_weekly.csv"
WHERE = "year in ('2022','2023','2024','2025')"
SELECT = "states,year,week,label,m1,m1_flag,location1,location2,sort_order"
PAGE = 50_000


def fetch(params: dict, retries: int = 5) -> str:
    url = URL + "?" + urllib.parse.urlencode(params)
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(url, timeout=300) as r:
                return r.read().decode("utf-8")
        except Exception as e:
            wait = 2 ** attempt * 5
            print(f"  retry in {wait}s after {e}", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(url)


def main():
    count = int(fetch({"$select": "count(*) AS n", "$where": WHERE}).splitlines()[1].strip('"'))
    offsets = range(0, count, PAGE)
    print(f"{count:,} rows in {len(offsets)} pages")

    def page(offset):
        rows = list(csv.reader(io.StringIO(fetch({
            "$select": SELECT, "$where": WHERE, "$order": "sort_order,states,label",
            "$limit": PAGE, "$offset": offset}))))
        print(f"  offset {offset:,}: {len(rows) - 1:,}")
        return rows

    with ThreadPoolExecutor(max_workers=6) as pool:
        pages = list(pool.map(page, offsets))

    OUT.parent.mkdir(parents=True, exist_ok=True)
    total = 0
    with OUT.open("w", newline="") as f:
        w = csv.writer(f)
        w.writerow(pages[0][0])
        for rows in pages:
            w.writerows(rows[1:])
            total += len(rows) - 1
    print(f"wrote {total:,} rows to {OUT}")
    if total != count:
        raise RuntimeError(f"expected {count:,}, got {total:,}")


if __name__ == "__main__":
    main()
