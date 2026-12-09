curl --fail --silent --show-error 'http://127.0.0.1:9090/api/v1/query?query=nginx_up' | python3 -c 'import json,sys; r=json.load(sys.stdin)["data"]["result"]; assert r and float(r[0]["value"][1]) == 1, r; print("nginx_up:", r[0]["value"][1])'

curl --fail --silent --show-error http://localhost:3001/api/dashboards/uid/local-observability | python3 -c 'import json,sys; d=json.load(sys.stdin)["dashboard"]; names={p["title"] for p in d["panels"]}; required={"Web request rate", "Web active connections", "API, web, and Collector logs"}; missing=required-names; assert not missing, f"missing dashboard panels: {sorted(missing)}"; print(d["title"]); print("panels:", ", ".join(p["title"] for p in d["panels"])); print("datasources:", ", ".join(sorted({p["datasource"]["uid"] for p in d["panels"]})))'

