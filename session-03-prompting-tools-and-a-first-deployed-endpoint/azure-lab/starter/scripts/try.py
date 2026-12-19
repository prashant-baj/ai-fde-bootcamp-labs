"""Call the endpoint, locally or deployed.

    python scripts/try.py --url http://127.0.0.1:8000 --customer CUST-ACME \
        --email "Where is 4471? The carton looked crushed."
"""
import argparse
import json

import httpx

p = argparse.ArgumentParser()
p.add_argument("--url", default="http://127.0.0.1:8000")
p.add_argument("--customer", default="CUST-ACME")
p.add_argument("--email", required=True)
a = p.parse_args()
r = httpx.post(f"{a.url.rstrip('/')}/triage", json={"customer_id": a.customer, "email_text": a.email}, timeout=60)
print(r.status_code)
try:
    print(json.dumps(r.json(), indent=2))
except ValueError:
    print(r.text or "(empty response)")
    print("The app did not return JSON: read the last lines in the terminal running uvicorn.")
