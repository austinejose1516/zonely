"""Build Zonely/Resources/cities.tsv from GeoNames files (CC BY 4.0).

Usage: python3 -I scripts/make-cities.py <folder with the GeoNames files> <output.tsv>
Files needed: cities15000.txt, countryInfo.txt, admin1CodesASCII.txt
from https://download.geonames.org/export/dump/
"""
import csv
import sys
from collections import Counter
from pathlib import Path

MIN_POPULATION = 100_000
SHORT_COUNTRY_NAMES = {"US": "USA", "GB": "United Kingdom", "AE": "UAE", "CD": "DR Congo", "NL": "Netherlands"}


def read_rows(path: Path) -> list[list[str]]:
    with path.open(encoding="utf-8", newline="") as file:
        rows = csv.reader(file, delimiter="\t", quoting=csv.QUOTE_NONE)
        return [row for row in rows if row and not row[0].startswith("#")]


def main(source: Path, output: Path) -> None:
    countries = {row[0]: row[4] for row in read_rows(source / "countryInfo.txt")} | SHORT_COUNTRY_NAMES
    states = {row[0]: row[1] for row in read_rows(source / "admin1CodesASCII.txt")}
    cities = [
        row for row in read_rows(source / "cities15000.txt")
        if row[7] not in {"PPLX", "PPLH", "PPLQ", "PPLW"}  # parts of a city, or places nobody lives in now
        and (int(row[14]) >= MIN_POPULATION or row[7] == "PPLC")
    ]
    cities.sort(key=lambda row: -int(row[14]))
    same_name = Counter((row[1], row[8]) for row in cities)
    with output.open("w", encoding="utf-8") as file:
        for row in cities:
            name, latitude, longitude, country, state, zone = row[1], row[4], row[5], row[8], row[10], row[17]
            needs_state = country == "US" or same_name[(name, country)] > 1
            state_name = states.get(f"{country}.{state}", "") if needs_state else ""
            region = ", ".join(part for part in (state_name, countries[country]) if part)
            file.write("\t".join((name, region, zone, f"{float(latitude):.2f}", f"{float(longitude):.2f}")) + "\n")
    print(f"{len(cities)} cities")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
