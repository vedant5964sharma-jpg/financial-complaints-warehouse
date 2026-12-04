"""Select warehouse fields from a CFPB complaint export."""
import csv
import sys
from datetime import date, datetime

FIELDS = {
    "complaint_id": "Complaint ID",
    "received": "Date received",
    "forwarded": "Date sent to company",
    "company": "Company",
    "product": "Product",
    "issue": "Issue",
    "timely": "Timely response?",
}


def normalize_date(value):
    for parse in (date.fromisoformat, lambda text: datetime.strptime(text, "%m/%d/%Y").date()):
        try:
            return parse(value).isoformat()
        except ValueError:
            pass
    return value  # SQL retains and excludes invalid input.


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: python3 prepare_csv.py complaints.csv > normalized.csv")
    with open(sys.argv[1], encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        missing = set(FIELDS.values()) - set(reader.fieldnames or ())
        if missing:
            sys.exit("Missing CSV columns: " + ", ".join(sorted(missing)))
        writer = csv.DictWriter(sys.stdout, fieldnames=list(FIELDS))
        writer.writeheader()
        for record in reader:
            row = {field: record[column] or "" for field, column in FIELDS.items()}
            for field in ("received", "forwarded"):
                row[field] = normalize_date(row[field].strip())
            writer.writerow(row)
