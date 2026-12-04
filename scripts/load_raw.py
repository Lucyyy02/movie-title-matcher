"""Load raw MovieLens and IMDb data into DuckDB (schema `raw`).

Usage:
    python scripts/load_raw.py              # download real data -> data/movies.duckdb
    python scripts/load_raw.py --fixtures   # small hand-made fixtures -> data/ci.duckdb

Everything is loaded as text; typing and cleanup happen in dbt staging models.
"""

import argparse
import pathlib
import urllib.request
import zipfile

import duckdb

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
RAW = DATA / "raw"
FIXTURES = ROOT / "fixtures"

MOVIELENS_URL = "https://files.grouplens.org/datasets/movielens/ml-latest-small.zip"
IMDB_URLS = {
    "title.basics.tsv.gz": "https://datasets.imdbws.com/title.basics.tsv.gz",
    "title.akas.tsv.gz": "https://datasets.imdbws.com/title.akas.tsv.gz",
}

# IMDb TSVs use \N for nulls and contain stray quote characters, so quoting is disabled.
IMDB_READ = "delim='\\t', header=true, quote='', escape='', nullstr='\\N', all_varchar=true"
CSV_READ = "header=true, all_varchar=true"


def download(url: str, dest: pathlib.Path) -> pathlib.Path:
    if not dest.exists():
        print(f"Downloading {url}")
        urllib.request.urlretrieve(url, dest)
    return dest


def fetch_real_files() -> dict:
    RAW.mkdir(parents=True, exist_ok=True)
    zip_path = download(MOVIELENS_URL, RAW / "ml-latest-small.zip")
    with zipfile.ZipFile(zip_path) as z:
        z.extractall(RAW)
    files = {
        "movies": RAW / "ml-latest-small" / "movies.csv",
        "links": RAW / "ml-latest-small" / "links.csv",
    }
    for name, url in IMDB_URLS.items():
        files[name] = download(url, RAW / name)
    return {
        "movies": files["movies"],
        "links": files["links"],
        "basics": files["title.basics.tsv.gz"],
        "akas": files["title.akas.tsv.gz"],
    }


def fixture_files() -> dict:
    return {
        "movies": FIXTURES / "movielens_movies.csv",
        "links": FIXTURES / "movielens_links.csv",
        "basics": FIXTURES / "imdb_title_basics.tsv",
        "akas": FIXTURES / "imdb_title_akas.tsv",
    }


def load(con: duckdb.DuckDBPyConnection, files: dict, filter_imdb: bool) -> None:
    con.execute("create schema if not exists raw")
    con.execute(
        f"create or replace table raw.movielens_movies as "
        f"select * from read_csv('{files['movies']}', {CSV_READ})"
    )
    con.execute(
        f"create or replace table raw.movielens_links as "
        f"select * from read_csv('{files['links']}', {CSV_READ})"
    )

    # The full IMDb files hold every title type (~12M rows); keep films only to save space.
    basics_filter = "where titleType in ('movie', 'tvMovie')" if filter_imdb else ""
    con.execute(
        f"create or replace table raw.imdb_title_basics as "
        f"select * from read_csv('{files['basics']}', {IMDB_READ}) {basics_filter}"
    )

    akas_filter = (
        "where titleId in (select tconst from raw.imdb_title_basics)" if filter_imdb else ""
    )
    con.execute(
        f"create or replace table raw.imdb_title_akas as "
        f"select * from read_csv('{files['akas']}', {IMDB_READ}) {akas_filter}"
    )

    for table in ["movielens_movies", "movielens_links", "imdb_title_basics", "imdb_title_akas"]:
        n = con.execute(f"select count(*) from raw.{table}").fetchone()[0]
        print(f"raw.{table}: {n:,} rows")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fixtures", action="store_true", help="load small CI fixtures")
    args = parser.parse_args()

    DATA.mkdir(exist_ok=True)
    if args.fixtures:
        db_path, files, filter_imdb = DATA / "ci.duckdb", fixture_files(), False
    else:
        db_path, files, filter_imdb = DATA / "movies.duckdb", fetch_real_files(), True

    with duckdb.connect(str(db_path)) as con:
        load(con, files, filter_imdb)
    print(f"Loaded into {db_path}")


if __name__ == "__main__":
    main()
