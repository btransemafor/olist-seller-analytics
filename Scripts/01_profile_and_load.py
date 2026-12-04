from __future__ import annotations
import os
import argparse
from pathlib import Path
import sys

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

FILES = {
    "customers": "olist_customers_dataset.csv",
   # "geolocation": "olist_geolocation_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "product_category_name_translation": "product_category_name_translation.csv",
}

# Keep identifiers and postal codes as strings (postal codes can have leading zeros).
DTYPES = {
    "customers": {
        "customer_id": "string", "customer_unique_id": "string",
        "customer_zip_code_prefix": "string", "customer_state": "string"
    },
    # "geolocation": {
    #     "geolocation_zip_code_prefix": "string", "geolocation_state": "string"
    # },
    "order_items": {
        "order_id": "string", "product_id": "string", "seller_id": "string"
    },
    "order_payments": {"order_id": "string"},
    "order_reviews": {"review_id": "string", "order_id": "string"},
    "orders": {"order_id": "string", "customer_id": "string", "order_status": "string"},
    "products": {"product_id": "string"},
    "sellers": {
        "seller_id": "string", "seller_zip_code_prefix": "string", "seller_state": "string"
    },
    "product_category_name_translation": {},
}

LOAD_ORDER = [
    "customers", "sellers", "products", "product_category_name_translation",
    "orders", "order_items", "order_payments", "order_reviews"
]

DATE_COLUMNS = {
    "orders": [
        "order_purchase_timestamp", "order_approved_at",
        "order_delivered_carrier_date", "order_delivered_customer_date",
        "order_estimated_delivery_date"
    ],
    "order_items": ["shipping_limit_date"],
    "order_reviews": ["review_creation_date", "review_answer_timestamp"],
}

def read_sources(data_dir: Path) -> dict[str, pd.DataFrame]:
    data = {}
    for table, filename in FILES.items():
        path = data_dir / filename
        if not path.exists():
            raise FileNotFoundError(f"Missing source file: {path}")
        df = pd.read_csv(path, dtype=DTYPES.get(table, {}), low_memory=False)
        for col in DATE_COLUMNS.get(table, []):
            if col in df.columns:
                df[col] = pd.to_datetime(df[col], errors="coerce")
        data[table] = df
        print(f"Read {table:35s} {len(df):>10,} rows")
    return data

def profile_sources(data: dict[str, pd.DataFrame], out_dir: Path) -> None:
    rows = []
    summaries = []
    for table, df in data.items():
        summaries.append({
            "table": table,
            "row_count": len(df),
            "column_count": len(df.columns),
            "duplicate_rows": int(df.duplicated().sum()),
        })
        for col in df.columns:
            s = df[col]
            rows.append({
                "table": table,
                "column": col,
                "dtype": str(s.dtype),
                "row_count": len(df),
                "null_count": int(s.isna().sum()),
                "null_pct": round(float(s.isna().mean() * 100), 2) if len(df) else 0,
                "distinct_count": int(s.nunique(dropna=True)),
                "is_unique_non_null": bool(s.dropna().is_unique),
            })
    pd.DataFrame(rows).to_csv(out_dir / "column_profile.csv", index=False, encoding="utf-8-sig")
    pd.DataFrame(summaries).to_csv(out_dir / "table_summary.csv", index=False, encoding="utf-8-sig")
    print(f"Profiling reports saved to: {out_dir}")


def make_engine(server: str, database: str, driver: str, user: str):
    password = os.environ["OLIST_DB_PASSWORD"]
    odbc = (
        f"DRIVER={{{driver}}};"
        f"SERVER={server},1433;"
        f"DATABASE={database};"
        f"UID={user};PWD={{{password}}};"
        "Encrypt=yes;TrustServerCertificate=yes;"
    )
    url = URL.create("mssql+pyodbc", query={"odbc_connect": odbc})
    return create_engine(url, fast_executemany=True, pool_pre_ping=True)
def clear_tables(engine) -> None:
    # Child tables first to respect foreign keys.
    delete_order = [
        "order_reviews", "order_payments", "order_items", "orders",
        "geolocation", "product_category_name_translation",
        "products", "sellers", "customers"
    ]
    with engine.begin() as conn:
        for table in delete_order:
            conn.execute(text(f"DELETE FROM dbo.[{table}]"))
    print("Existing table rows deleted.")

def load_tables(data: dict[str, pd.DataFrame], engine) -> None:
    for table in LOAD_ORDER:
        df = data[table]
        print(f"Loading {table:35s} {len(df):>10,} rows ...")
        df.to_sql(
            name=table,
            con=engine,
            schema="dbo",
            if_exists="append",
            index=False,
            chunksize=1000,
            method=None,
        )
        print(f"Loaded {table}")

def validate_load(data: dict[str, pd.DataFrame], engine) -> None:
    print("\nSQL Server row counts:")
    with engine.connect() as conn:
        for table in LOAD_ORDER:
            count = conn.execute(text(f"SELECT COUNT_BIG(*) FROM dbo.[{table}]")).scalar_one()
            print(f"{table:35s} {count:>12,} (source: {len(data[table]):,})")

        fk = conn.execute(text("""
            SELECT
                OBJECT_NAME(parent_object_id) AS table_name,
                name AS foreign_key_name,
                is_disabled,
                is_not_trusted
            FROM sys.foreign_keys
            WHERE is_disabled = 1 OR is_not_trusted = 1;
        """)).fetchall()
        print("\nDisabled/untrusted foreign keys:", len(fk))
        for row in fk:
            print(row)

def main():
    parser = argparse.ArgumentParser(description="Profile Olist CSVs and load into SQL Server.")
    
    parser.add_argument("--data-dir", default="data")
    parser.add_argument("--server", default=r"#Your_Server")
    parser.add_argument("--database", default="OlistDB")
    parser.add_argument("--driver", default="ODBC Driver 17 for SQL Server")
    parser.add_argument("--user", default="admin")  
    parser.add_argument("--replace", action="store_true",
                        help="Delete existing table rows before loading. Use with care.")
    args = parser.parse_args()

    project_dir = Path(__file__).resolve().parents[1]
    data_dir = Path(args.data_dir).resolve()
    out_dir = project_dir / "output"
    out_dir.mkdir(exist_ok=True)

    data = read_sources(data_dir)
    profile_sources(data, out_dir)

    # engine = make_engine(args.server, args.database, args.driver)
    engine = make_engine(args.server, args.database, args.driver, args.user)
    try:
        # Test target database before modifying anything.
        with engine.connect() as conn:
            print("\nConnected:", conn.execute(text(
                "SELECT @@SERVERNAME + ' | ' + DB_NAME()"
            )).scalar_one())

        if args.replace:
            confirm = input("This will DELETE all rows in the target tables. Type DELETE to continue: ")
            if confirm != "DELETE":
                print("Cancelled.")
                return

        if args.replace:
            clear_tables(engine)

        load_tables(data, engine)
        validate_load(data, engine)
        print("\nETL completed.")
    finally:
        engine.dispose()

if __name__ == "__main__":
    main()
