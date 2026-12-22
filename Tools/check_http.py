"""Exercise the running local development server. Only use a disposable database."""
import concurrent.futures
import json
import urllib.request
import urllib.error
import uuid

def send(cmd=None, token="local-demo", expect=None):
    url = "http://127.0.0.1:8181/v1/" + ("sync" if cmd is None else "commands")
    data = json.dumps(cmd or {}).encode()
    req = urllib.request.Request(url, data, {"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        response = urllib.request.urlopen(req, timeout=8)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        if expect:
            assert response.status == expect, response.status
            return
        reply = json.load(response)
        status = {"reusedID":409,"stale":409,"insufficientCycles":422,"cooling":422,"maxLevel":422}
        assert response.status == status.get(reply["outcome"], 200), reply
        return reply

def purchase(revision, action="addCore"):
    return dict(id=str(uuid.uuid4()), expectedRevision=revision, action=action)

send(token="incorrect", expect=401)
send({"cycles": 100000000}, expect=400)
with concurrent.futures.ThreadPoolExecutor(12) as pool:
    started = list(pool.map(send, [None]*12))
    initial = started[-1]["machine"]
    assert all(r["machine"]["revision"]==0 for r in started), "Requires a fresh test database"
    cmd = purchase(0)
    same = list(pool.map(send, [cmd]*12))
    assert sorted(r["outcome"] for r in same) == ["applied"]+["duplicate"]*11
    assert all(r["machine"]["cores"]==2 and r["machine"]["revision"]==1 for r in same)
    assert send(dict(cmd,action="overclock"))["outcome"]=="reusedID"
    race = list(pool.map(send, [purchase(1,"addMemory") for _ in range(12)]))
    assert sorted(r["outcome"] for r in race)==["applied"]+["stale"]*11
    assert all(r["machine"]["memory"]==2 and r["machine"]["revision"]==2 for r in race)
boost = send(dict(purchase(2,"overclock"), cycles=10**12, asOf=9999999999, playerID=str(uuid.uuid4())))
assert boost["machine"]["cycles"] < 10**12 and boost["machine"]["revision"] == 3
assert boost["machine"]["boostEnds"] == boost["machine"]["asOf"] + 10
assert send(purchase(3,"overclock"))["outcome"] == "cooling"
replay = send(cmd)
assert replay["outcome"]=="duplicate" and replay["machine"]["revision"]==3
print("PASS   First login race, auth, malformed input, 12 retries, 12 concurrent buys, ID reuse, ignored client state, cooldown and replay.")
