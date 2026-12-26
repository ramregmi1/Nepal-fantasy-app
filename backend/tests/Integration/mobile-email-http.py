"""CI-only loopback smoke; never prints passwords, codes or bearer tokens."""
import json, pathlib, re, urllib.request, urllib.error, uuid, os

assert os.environ.get("NF_PHASE4_HTTP_INTEGRATION") == "1"
assert os.environ.get("DB_DATABASE") == "fantasy_integration"
base = "http://127.0.0.1:8765/api/v1/"
email = "synthetic-email-http@example.invalid"
password = "synthetic-unique-password"
installation = str(uuid.uuid4())
def call(path, body=None, token=None, expected=200):
    headers = {"Accept": "application/json"}
    if token: headers["Authorization"] = "Bearer " + token
    if body is not None: headers["Content-Type"] = "application/json"
    request = urllib.request.Request(base + path, headers=headers,
        data=json.dumps(body).encode() if body is not None else None)
    try:
        response = urllib.request.urlopen(request, timeout=20)
    except urllib.error.HTTPError as e:
        response = e
    assert response.status == expected, (path, response.status, expected)
    payload = response.read()
    return json.loads(payload) if payload else {}
def code():
    entries = pathlib.Path("pilot-backend/backend/storage/logs").glob("*.log")
    contents = "\n".join(p.read_text(errors="replace") for p in sorted(entries))
    codes = re.findall(r"one-time code in the Nepal Fantasy app:\s*([0-9]{8})", contents)
    assert codes, "No synthetic verification mail captured"
    return codes[-1]
def login(p, attempt, expected=200):
    return call("auth/login", {"email":email, "password":p, "installation_id":installation,
        "login_attempt":attempt, "login_nonce":str(uuid.uuid4())}, expected=expected)
registration = call("auth/register", {"email":email, "name":"Synthetic HTTP Fan",
    "password":password, "password_confirmation":password}, expected=202)
call("auth/verify-email", {"challenge_id":registration["challenge_id"], "code":code()})
token = login(password, 1)["access_token"]
assert call("auth/me",token=token)["user"]["provider"] == "email"
competitions = call("competitions",token=token)["data"]
season = competitions[0]["seasons"][0]["id"]
assert call("fixtures?season_id=" + str(season),token=token)["data"]
reset = call("auth/forgot-password", {"email":email}, expected=202)
new = "new-synthetic-password"
call("auth/reset-password", {"challenge_id":reset["challenge_id"], "code":code(),
    "password":new,"password_confirmation":new})
call("auth/me",token=token,expected=401)
login(password,2,401)
token = login(new,3)["access_token"]
call("auth/logout",{},token=token,expected=204)
call("auth/me",token=token,expected=401)
print("Synthetic email registration, verification, fixture access, reset and token revocation passed.")
