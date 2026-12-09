curl --fail --silent --show-error http://localhost:3001/api/dashboards/uid/local-observability | python3 -c 'import json,sys; d=json.load(sys.stdin)["dashboard"]; print(d["title"]); print("panels:", ", ".join(p["title"] for p in d["panels"])); print("datasources:", ", ".join(sorted({p["datasource"]["uid"] for p in d["panels"]})))'

