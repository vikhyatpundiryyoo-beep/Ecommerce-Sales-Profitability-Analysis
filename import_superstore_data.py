"""
import_superstore_data.py

Imports final_superstore_analysis.csv into ecommerce_analysis.superstore_analysis

  python import_superstore_data.py --check    reads the CSV only (no database needed)
  python import_superstore_data.py            checks the CSV, then imports it into MySQL

Safe by design:
  * your MySQL password is typed when you run the script - it is never saved in this file
  * all rows go in as ONE transaction: it is committed only if the row count and the
    Sales / Profit totals are exactly right, otherwise it is rolled back (nothing saved)
  * it never drops, deletes or truncates anything
  * it stops if the table already contains rows, so it can never create duplicates
"""

import csv
import getpass
import os
import re
import sys
from collections import Counter, namedtuple
from datetime import datetime
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP

# ------------------------------- SETTINGS ---------------------------------
CSV_PATH = r"C:\Users\VIKHYAT PUNDIR\Downloads\Ecommerce-Sales-Profitability-Analysis\dataset\final_superstore_analysis.csv"
DB_HOST = "127.0.0.1"
DB_PORT = 3306
DB_NAME = "ecommerce_analysis"
TABLE_NAME = "superstore_analysis"

EXPECTED_ROWS = 9994
EXPECTED_COLUMNS = 25
EXPECTED_SALES = Decimal("2297200.86")
EXPECTED_PROFIT = Decimal("286397.02")
BATCH_SIZE = 1000
# --------------------------------------------------------------------------

INT_TYPES = {"tinyint", "smallint", "mediumint", "int", "integer", "bigint"}
DEC_TYPES = {"decimal", "numeric"}
FLOAT_TYPES = {"float", "double"}
DATE_TYPES = {"date", "datetime", "timestamp"}
DATE_FORMATS = ["%Y-%m-%d", "%m/%d/%Y", "%d/%m/%Y", "%d-%m-%Y",
                "%m-%d-%Y", "%Y/%m/%d", "%d-%b-%Y", "%d-%b-%y"]
TWO_PLACES = Decimal("0.01")

Col = namedtuple("Col", "name dtype ctype nullable csv_i")


# ------------------------------- helpers ----------------------------------
def banner(text):
    print("\n" + "=" * 70)
    print(" " + text)
    print("=" * 70)


def stop(message):
    print("\nSTOP: " + message)
    sys.exit(1)


def norm(name):
    """'Row ID', 'Row_ID' and 'row id' all become 'rowid'."""
    return re.sub(r"[^a-z0-9]", "", name.lower())


def to_text(value):
    if isinstance(value, (bytes, bytearray)):
        return value.decode("utf-8")
    return value


def money(value):
    return Decimal(value).quantize(TWO_PLACES, rounding=ROUND_HALF_UP)


def parse_date(text, fmt):
    return datetime.strptime(text.strip().split(" ")[0], fmt).date()


def read_csv_file(path):
    for encoding in ("utf-8-sig", "cp1252", "latin-1"):
        try:
            with open(path, newline="", encoding=encoding) as f:
                return encoding, list(csv.reader(f))
        except UnicodeDecodeError:
            continue
    stop("The CSV could not be decoded with any common encoding.")


def convert(raw, dtype, date_fmt):
    """Turn one CSV text value into the Python value that matches the MySQL column type."""
    v = raw.strip()
    if v == "":
        return None
    try:
        if dtype in INT_TYPES:
            d = Decimal(v.replace(",", ""))
            if d != d.to_integral_value():
                raise ValueError("%s is not a whole number" % ascii(v))
            return int(d)
        if dtype in DEC_TYPES:
            return Decimal(v.replace(",", ""))
        if dtype in FLOAT_TYPES:
            return float(v.replace(",", ""))
        if dtype in DATE_TYPES:
            return parse_date(v, date_fmt)
    except InvalidOperation:
        raise ValueError("%s is not a valid number" % ascii(v))
    return v  # text column: keep exactly as it is in the CSV


# ----------------------- PART 1: inspect the CSV --------------------------
def inspect_csv():
    banner("PART 1 - INSPECTING THE CSV")
    if not os.path.exists(CSV_PATH):
        stop("Cannot find the CSV file:\n  " + CSV_PATH)
    try:
        encoding, all_rows = read_csv_file(CSV_PATH)
    except csv.Error as e:
        stop("The CSV could not be read: %s" % e)
    if not all_rows:
        stop("The CSV file is empty.")

    header = [h.strip() for h in all_rows[0]]
    body = all_rows[1:]
    rows = [r for r in body if any(c.strip() for c in r)]
    problems = []

    print("File encoding detected      : %s" % encoding)
    print("Columns found               : %d (expected %d)" % (len(header), EXPECTED_COLUMNS))
    for n, h in enumerate(header, 1):
        print("   %2d. %s" % (n, h))
    print("Data rows found             : {:,} (expected {:,})".format(len(rows), EXPECTED_ROWS))
    print("Blank lines skipped         : %d" % (len(body) - len(rows)))

    if len(header) != EXPECTED_COLUMNS:
        problems.append("Expected %d columns but found %d." % (EXPECTED_COLUMNS, len(header)))
    if len(rows) != EXPECTED_ROWS:
        problems.append("Expected {:,} data rows but found {:,}.".format(EXPECTED_ROWS, len(rows)))

    bad_width = [n for n, r in enumerate(rows, 1) if len(r) != len(header)]
    print("Rows with wrong field count : %d" % len(bad_width))
    if bad_width:
        problems.append("%d rows do not have %d fields (first one: data row %d)."
                        % (len(bad_width), len(header), bad_width[0]))

    idx = {norm(h): i for i, h in enumerate(header)}
    needed = {"orderdate": "Order Date", "shipdate": "Ship Date",
              "shippingdays": "Shipping Days", "sales": "Sales", "profit": "Profit"}
    missing = [label for key, label in needed.items() if key not in idx]
    if missing:
        problems.append("These columns were not found in the CSV header: " + ", ".join(missing))

    if problems:               # the checks below need these basics to be right
        print_problems_and_exit(problems)

    # empty cells
    empties = Counter()
    for r in rows:
        for i, cell in enumerate(r):
            if cell.strip() == "":
                empties[i] += 1
    if empties:
        print("Empty cells (will be stored as NULL):")
        for i, n in sorted(empties.items()):
            print("   %-16s %d" % (header[i], n))
    else:
        print("Empty cells                 : none")

    # date format: pick the format where Ship Date - Order Date == Shipping Days
    oi, si, di = idx["orderdate"], idx["shipdate"], idx["shippingdays"]
    best_fmt, best_score = None, -1
    for fmt in DATE_FORMATS:
        score = 0
        for r in rows:
            try:
                gap = (parse_date(r[si], fmt) - parse_date(r[oi], fmt)).days
                if gap == int(Decimal(r[di].strip())):
                    score += 1
            except (ValueError, InvalidOperation):
                pass
        if score > best_score:
            best_fmt, best_score = fmt, score
    pct = 100.0 * best_score / len(rows)
    print("Date format detected        : %s  (Ship - Order = Shipping Days in %.2f%% of rows)"
          % (best_fmt, pct))
    if pct < 99.0:
        problems.append("Could not work out the date format reliably (best match %.2f%%)." % pct)
    else:
        print("   Example: Order Date %s -> %s" % (ascii(rows[0][oi]), parse_date(rows[0][oi], best_fmt)))

    # totals
    totals = {}
    for key in ("sales", "profit"):
        total = Decimal(0)
        for r in rows:
            v = r[idx[key]].strip().replace(",", "")
            if v:
                try:
                    total += Decimal(v)
                except InvalidOperation:
                    problems.append("Non-numeric value %s in column %s." % (ascii(v), key.title()))
                    break
        totals[key] = money(total)
    print("Total Sales in CSV          : {:,.2f}  (expected {:,.2f})".format(totals["sales"], EXPECTED_SALES))
    print("Total Profit in CSV         : {:,.2f}  (expected {:,.2f})".format(totals["profit"], EXPECTED_PROFIT))
    if totals["sales"] != EXPECTED_SALES:
        problems.append("Sales total in the CSV does not match the expected total.")
    if totals["profit"] != EXPECTED_PROFIT:
        problems.append("Profit total in the CSV does not match the expected total.")

    # duplicate Row IDs
    if "rowid" in idx:
        counts = Counter(r[idx["rowid"]].strip() for r in rows)
        dups = [k for k, v in counts.items() if v > 1]
        print("Duplicate Row IDs           : %d" % len(dups))
        if dups:
            problems.append("Duplicate Row ID values, for example: " + ", ".join(ascii(d) for d in dups[:5]))

    # information only
    if "postalcode" in idx:
        short = sum(1 for r in rows
                    if r[idx["postalcode"]].strip().isdigit() and len(r[idx["postalcode"]].strip()) < 5)
        print("Postal codes under 5 digits : %d  (info only - leading zero was lost; stored as-is)" % short)

    if problems:
        print_problems_and_exit(problems)
    print("\nCSV CHECK PASSED: the file is ready to import.")
    return {"header": header, "rows": rows, "date_fmt": best_fmt}


def print_problems_and_exit(problems):
    print("\nPROBLEMS FOUND IN THE CSV:")
    for p in problems:
        print("  - " + p)
    stop("Nothing was imported. Copy this whole output and send it to me.")


# ----------------------- PART 2: import into MySQL ------------------------
def import_to_mysql(info):
    banner("PART 2 - IMPORTING INTO MYSQL")
    try:
        import mysql.connector
    except ImportError:
        stop("The MySQL connector is not installed. Run:  pip install mysql-connector-python")

    user = input("MySQL username [root]: ").strip() or "root"
    password = getpass.getpass("MySQL password (typing is hidden - that is normal): ")
    try:
        conn = mysql.connector.connect(host=DB_HOST, port=DB_PORT, user=user, password=password,
                                       database=DB_NAME, charset="utf8mb4", connection_timeout=10)
    except mysql.connector.Error as e:
        stop("Could not connect to MySQL: %s\n  Check the username/password, and that the "
             "MySQL80 service is running." % e)
    cur = conn.cursor()
    print("Connected to database '%s' as '%s'." % (DB_NAME, user))

    try:
        # --- read the real structure of the table ---
        cur.execute("""SELECT COLUMN_NAME, DATA_TYPE, COLUMN_TYPE, IS_NULLABLE
                       FROM information_schema.COLUMNS
                       WHERE TABLE_SCHEMA = %s AND TABLE_NAME = %s
                       ORDER BY ORDINAL_POSITION""", (DB_NAME, TABLE_NAME))
        table_cols = [tuple(to_text(x) for x in row) for row in cur.fetchall()]
        if not table_cols:
            stop("Table %s.%s was not found." % (DB_NAME, TABLE_NAME))

        cur.execute("SELECT COUNT(*) FROM `%s`" % TABLE_NAME)
        existing = cur.fetchone()[0]
        if existing:
            stop("Table %s already has {:,} rows, so nothing was imported.\n"
                 "  To start again, empty ONLY this table in Workbench (your other 4 tables are not touched):\n"
                 "      TRUNCATE TABLE %s.%s;\n"
                 "  then run this script again.".format(existing) % (TABLE_NAME, DB_NAME, TABLE_NAME))

        cur.execute("""SELECT COLUMN_NAME FROM information_schema.KEY_COLUMN_USAGE
                       WHERE TABLE_SCHEMA = %s AND TABLE_NAME = %s AND CONSTRAINT_NAME = 'PRIMARY'
                       ORDER BY ORDINAL_POSITION""", (DB_NAME, TABLE_NAME))
        pk_cols = [to_text(r[0]) for r in cur.fetchall()]

        # --- match CSV columns to table columns by NAME (so the order can never go wrong) ---
        header = info["header"]
        csv_index = {norm(h): i for i, h in enumerate(header)}
        mapping, unmatched = [], []
        for name, dtype, ctype, nullable in table_cols:
            i = csv_index.get(norm(name))
            if i is None:
                unmatched.append(name)
            else:
                mapping.append(Col(name, dtype.lower(), ctype, nullable, i))
        table_keys = {norm(c[0]) for c in table_cols}
        extra_csv = [h for h in header if norm(h) not in table_keys]
        if unmatched or extra_csv:
            stop("Column names do not match.\n  In the table but not the CSV: %s\n  In the CSV but not the table: %s"
                 % (unmatched or "none", extra_csv or "none"))

        same_order = [norm(c[0]) for c in table_cols] == [norm(h) for h in header]
        print("\nColumn mapping (CSV column -> MySQL column : MySQL type)")
        for m in mapping:
            print("   %-15s -> %-15s : %s" % (header[m.csv_i], m.name, m.ctype))
        print("Same column order in CSV and table: %s (the INSERT lists columns by name either way)"
              % ("yes" if same_order else "no"))
        print("Primary key: %s" % (", ".join(pk_cols) if pk_cols else "none"))

        # --- convert every row to the right type ---
        data, errors = [], []
        for n, r in enumerate(info["rows"], 1):
            out = []
            for m in mapping:
                try:
                    val = convert(r[m.csv_i], m.dtype, info["date_fmt"])
                    if val is None and m.nullable == "NO":
                        raise ValueError("empty value, but column %s does not allow NULL" % m.name)
                except ValueError as e:
                    errors.append((n, m.name, r[m.csv_i], str(e)))
                    val = None
                out.append(val)
            data.append(tuple(out))
        if errors:
            print("\nPROBLEMS CONVERTING VALUES (%d in total, first 10 shown):" % len(errors))
            for n, col, raw, why in errors[:10]:
                print("  data row %d, column %s, value %s: %s" % (n, col, ascii(raw), why))
            stop("Nothing was imported. Copy this whole output and send it to me.")

        # --- duplicate primary keys ---
        if pk_cols:
            pos = {m.name: k for k, m in enumerate(mapping)}
            keys = Counter(tuple(row[pos[c]] for c in pk_cols) for row in data)
            dups = [k for k, v in keys.items() if v > 1]
            if dups:
                stop("Duplicate primary key values found, for example: %s" % (dups[:5],))
        print("Values converted: {:,} rows ready, no duplicate keys.".format(len(data)))

        # --- insert everything in ONE transaction ---
        col_list = ", ".join("`%s`" % m.name for m in mapping)
        marks = ", ".join(["%s"] * len(mapping))
        insert_sql = "INSERT INTO `%s` (%s) VALUES (%s)" % (TABLE_NAME, col_list, marks)
        print("\nInserting rows...")
        for start in range(0, len(data), BATCH_SIZE):
            cur.executemany(insert_sql, data[start:start + BATCH_SIZE])
            print("   {:,} / {:,}".format(min(start + BATCH_SIZE, len(data)), len(data)))

        # --- verify BEFORE saving ---
        sales_col = next(m.name for m in mapping if norm(m.name) == "sales")
        profit_col = next(m.name for m in mapping if norm(m.name) == "profit")
        cur.execute("SELECT COUNT(*), SUM(`%s`), SUM(`%s`) FROM `%s`" % (sales_col, profit_col, TABLE_NAME))
        count, sales, profit = cur.fetchone()
        sales, profit = money(Decimal(str(sales))), money(Decimal(str(profit)))

        ok_rows = count == EXPECTED_ROWS
        ok_sales = sales == EXPECTED_SALES
        ok_profit = profit == EXPECTED_PROFIT
        banner("VERIFICATION (before saving)")
        print(" Rows in table : {:>14,}   expected {:>14,}   {}".format(count, EXPECTED_ROWS, "OK" if ok_rows else "MISMATCH"))
        print(" Total Sales   : {:>14,.2f}   expected {:>14,.2f}   {}".format(sales, EXPECTED_SALES, "OK" if ok_sales else "MISMATCH"))
        print(" Total Profit  : {:>14,.2f}   expected {:>14,.2f}   {}".format(profit, EXPECTED_PROFIT, "OK" if ok_profit else "MISMATCH"))

        if ok_rows and ok_sales and ok_profit:
            conn.commit()
            print("\nALL CHECKS PASSED - the data is saved (committed).")
            print("Next: run the verification query in MySQL Workbench to see it for yourself.")
        else:
            conn.rollback()
            print("\nA check failed, so everything was ROLLED BACK - the table is still empty.")
            print("Most common cause: the Sales/Profit columns store fewer decimal places than the CSV")
            print("(see the 'MySQL type' column above). Copy this whole output and send it to me.")
            sys.exit(1)

    except mysql.connector.Error as e:
        conn.rollback()
        print("\nMySQL reported an error, so everything was ROLLED BACK (nothing saved):")
        print("   %s" % e)
        print("Copy this whole output and send it to me.")
        sys.exit(1)
    finally:
        cur.close()
        conn.close()


if __name__ == "__main__":
    info = inspect_csv()
    if "--check" in sys.argv:
        print("\n(--check mode: the database was not touched.)")
    else:
        import_to_mysql(info)