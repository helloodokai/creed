"""Record a run of a Creed server as a replay for the website: the workspace as the page first saw it,
then every event with the milliseconds since the question was sent.

    python3 scripts/record.py "Go through my inbox and handle everything that needs doing." > site/replay.json
"""
import json
import sys
import time
import urllib.request

BASE = "http://127.0.0.1:8090"


def main(asks):
    state = json.load(urllib.request.urlopen(f"{BASE}/api/state"))
    run = {"state": state, "asks": []}
    for ask in asks:
        events = []
        t0 = time.monotonic()
        req = urllib.request.Request(f"{BASE}/api/ask", data=ask.encode(), method="POST")
        with urllib.request.urlopen(req, timeout=900) as r:
            for raw in r:
                line = raw.decode().rstrip("\n")
                if line.startswith("data: "):
                    events.append({"t": round((time.monotonic() - t0) * 1000), "e": json.loads(line[6:])})
        run["asks"].append({"ask": ask, "events": events})
    json.dump(run, sys.stdout)


if __name__ == "__main__":
    main(sys.argv[1:])
