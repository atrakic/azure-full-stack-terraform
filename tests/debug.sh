python3 -c 'import json,time,urllib.parse,urllib.request; p=urllib.parse.urlencode({"query":"{service=\"web\"}","start":str(time.time_ns()-300_000_000_000),"end":str(time.time_ns()),"limit":"5","direction":"BACKWARD"}); d=json.load(urllib.request.urlopen("http://127.0.0.1:3100/loki/api/v1/query_range?"+p)); streams=d["data"]["result"]; assert streams, d; print("web log streams:", len(streams)); print("sample:", streams[0]["values"][0][1])'

curl --fail --silent --show-error 'http://127.0.0.1:9090/api/v1/query?query=nginx_up' | python3 -c 'import json,sys; r=json.load(sys.stdin)["data"]["result"]; assert r and float(r[0]["value"][1]) == 1, r; print("nginx_up:", r[0]["value"][1])'

curl --fail --silent --show-error http://localhost:3001/api/dashboards/uid/local-observability | python3 -c 'import json,sys; d=json.load(sys.stdin)["dashboard"]; names={p["title"] for p in d["panels"]}; required={"Web request rate", "Web active connections", "Web access and error logs"}; missing=required-names; assert not missing, f"missing dashboard panels: {sorted(missing)}"; print(d["title"]); print("panels:", ", ".join(p["title"] for p in d["panels"])); print("datasources:", ", ".join(sorted({p["datasource"]["uid"] for p in d["panels"]})))'

python3 -c 'import json,time,urllib.parse,urllib.request; p=urllib.parse.urlencode({"query":"{service=\"web\"}","start":str(time.time_ns()-300_000_000_000),"end":str(time.time_ns()),"limit":"5","direction":"BACKWARD"}); d=json.load(urllib.request.urlopen("http://127.0.0.1:3100/loki/api/v1/query_range?"+p)); streams=d["data"]["result"]; assert streams, d; print("web log streams:", len(streams)); print("sample:", streams[0]["values"][0][1])'



for request in 1 2 3; do curl --fail --silent --show-error http://127.0.0.1:8080/api/v1 >/dev/null; done
sleep 3
python3 -c 'import json,time,urllib.parse,urllib.request; p=urllib.parse.urlencode({"query":"{service=\"web\"}","start":str(time.time_ns()-300_000_000_000),"end":str(time.time_ns()),"limit":"5","direction":"BACKWARD"}); d=json.load(urllib.request.urlopen("http://127.0.0.1:3100/loki/api/v1/query_range?"+p)); streams=d["data"]["result"]; assert streams, d; print("web log streams:", len(streams)); print("sample:", streams[0]["values"][0][1])'

# 
docker compose -f compose.yml -f compose.monitoring.yml exec -T web cat /etc/nginx/conf.d/default.conf

# 
docker compose -f compose.yml -f compose.monitoring.yml logs --no-color --tail=40 alloy | grep -E 'syslog|error|warn|Alloy is running'

# 
curl --fail --silent --show-error http://127.0.0.1:3100/loki/api/v1/labels
curl --fail --silent --show-error http://127.0.0.1:12345/metrics | grep -E 'loki_source_syslog|loki_write|syslog'

# 
docker compose -f compose.yml -f compose.monitoring.yml logs --no-color --tail=40 alloy | grep -E 'syslog|error|warn|Alloy is running'

# 
docker run --rm --network azure-full-stack-terraform_default python:3-alpine python -c 'import socket; s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.sendto(b"<14>Dec 09 21:00:00 web nginx: syslog pipeline smoke test",("alloy",1514))' && sleep 2 && curl --fail --silent --show-error http://127.0.0.1:12345/metrics | grep 'loki_source_syslog_entries_total'


# 
docker run --rm --network azure-full-stack-terraform_default python:3-alpine python -c 'import socket; s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.sendto(b"<14>Dec  9 20:30:00 web nginx: valid RFC3164 smoke test",("alloy",1514))' && sleep 2 && printf '%s\n' '--- Alloy syslog metric ---' && curl --fail --silent --show-error http://127.0.0.1:12345/metrics | grep 'loki_source_syslog_entries_total' && printf '%s\n' '--- Loki query ---' && curl --fail --silent --show-error --get --data-urlencode 'query={service="web"}' http://127.0.0.1:3100/loki/api/v1/query


#
printf '%s\n' '--- Loki query response ---' && curl --silent --show-error --get --data-urlencode 'query={service="web"}' http://127.0.0.1:3100/loki/api/v1/query && printf '\n%s\n' '--- Loki labels ---' && curl --silent --show-error http://127.0.0.1:3100/loki/api/v1/labels

#
printf '%s\n' '--- Loki query response ---' && curl --silent --show-error --get --data-urlencode 'query={service="web"}' http://127.0.0.1:3100/loki/api/v1/query && printf '\n%s\n' '--- Loki labels ---' && curl --silent --show-error http://127.0.0.1:3100/loki/api/v1/labels


#
printf '%s\n' '--- Loki query response ---' && curl --silent --show-error --get --data-urlencode 'query={service="web"}' http://127.0.0.1:3100/loki/api/v1/query && printf '\n%s\n' '--- Loki labels ---' && curl --silent --show-error http://127.0.0.1:3100/loki/api/v1/labels


#
printf '%s\n' '--- Loki query response ---' && curl --silent --show-error --get --data-urlencode 'query={service="web"}' http://127.0.0.1:3100/loki/api/v1/query && printf '\n%s\n' '--- Loki labels ---' && curl --silent --show-error http://127.0.0.1:3100/loki/api/v1/labels

# Inspect grafana dashboard currently loaded
curl --fail --silent --show-error http://127.0.0.1:3001/api/dashboards/uid/local-observability | python3 -c 'import json,sys; d=json.load(sys.stdin)["dashboard"]; print("dashboard:", d["title"]); print("panels:", [(p["title"], [t.get("expr") for t in p.get("targets",[])]) for p in d["panels"]])'