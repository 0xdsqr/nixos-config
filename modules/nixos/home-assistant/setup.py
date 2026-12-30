"""Finishes Home Assistant's first run and adds integrations, through its API.

Home Assistant keeps accounts and integrations in its own storage, with no
place for them in configuration.yaml. Running this again changes nothing that
is already there.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

URL = "http://127.0.0.1:8123"
CLIENT = {"client_id": f"{URL}/"}
REDIRECT = {"redirect_uri": f"{URL}/"}


def call(method, path, body=None, token=None, form=False):
    headers = {"Authorization": f"Bearer {token}"} if token else {}
    data = None
    if form:
        data = urllib.parse.urlencode(body).encode()
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(URL + path, data, headers, method=method)
    with urllib.request.urlopen(request, timeout=60) as response:
        text = response.read()
    return json.loads(text) if text else None


def wait_for(what, attempt, minutes=5):
    """Repeats `attempt` until it returns something."""
    deadline = time.monotonic() + minutes * 60
    problem = "no answer"
    while time.monotonic() < deadline:
        try:
            if (result := attempt()) is not None:
                return result
        except (OSError, ValueError) as error:
            problem = error
        time.sleep(2)
    sys.exit(f"Gave up waiting for {what}: {problem}")


def first_run_steps():
    """The first-run steps still to do. The page is gone once all are done."""
    # The web app starts after the first-run page, so then a 404 means done.
    call("GET", "/manifest.json")
    try:
        steps = call("GET", "/api/onboarding")
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return set()
        raise
    return {step["step"] for step in steps if not step["done"]}


def log_in(username, password):
    flow = call("POST", "/auth/login_flow", {**CLIENT, **REDIRECT, "handler": ["homeassistant", None]})
    result = call(
        "POST",
        f"/auth/login_flow/{flow['flow_id']}",
        {**CLIENT, "username": username, "password": password},
    )
    if result["type"] != "create_entry":
        sys.exit(f"Home Assistant refused the login of {username}: {result.get('errors') or result.get('step_id')}")
    return result["result"]


def add_integration(domain, answers, token):
    """Answers the same single form the web page shows."""

    def attempt():
        flows = "/api/config/config_entries/flow"
        flow = call("POST", flows, {"handler": domain}, token)
        if flow["type"] == "form":
            flow = call("POST", f"{flows}/{flow['flow_id']}", answers, token)
        if flow["type"] == "create_entry":
            return True
        if flow["type"] == "form":
            call("DELETE", f"{flows}/{flow['flow_id']}", token=token)
        raise ValueError(flow.get("errors") or flow.get("reason") or flow["type"])

    # The service it connects to may still be starting.
    wait_for(f"the {domain} integration", attempt, minutes=3)
    print(f"Added the {domain} integration")


def main():
    settings = json.loads(Path(sys.argv[1]).read_text())
    credentials = Path(os.environ["CREDENTIALS_DIRECTORY"])
    username = settings["user"]
    password = (credentials / "password").read_text().strip()

    todo = wait_for("Home Assistant", first_run_steps)

    if "user" in todo:
        account = {"name": username, "username": username, "password": password, "language": "en"}
        code = call("POST", "/api/onboarding/users", {**CLIENT, **account})["auth_code"]
        print(f"Created the account {username}")
    else:
        code = log_in(username, password)

    grant = {**CLIENT, "grant_type": "authorization_code", "code": code}
    session = call("POST", "/auth/token", grant, form=True)
    token = session["access_token"]
    try:
        wait_for(
            "Home Assistant to finish starting",
            lambda: call("GET", "/api/config", token=token)["state"] == "RUNNING" or None,
        )

        for step in ("core_config", "analytics", "integration"):
            if step in todo:
                body = {**CLIENT, **REDIRECT} if step == "integration" else {}
                call("POST", f"/api/onboarding/{step}", body, token)

        present = {entry["domain"] for entry in call("GET", "/api/config/config_entries/entry", token=token)}
        for domain, answers in settings["integrations"].items():
            if domain in present:
                continue
            password_file = credentials / f"{domain}-password"
            if password_file.exists():
                answers["password"] = password_file.read_text().strip()
            add_integration(domain, answers, token)
    finally:
        call("POST", "/auth/revoke", {"token": session["refresh_token"]}, form=True)


try:
    main()
except urllib.error.HTTPError as error:
    sys.exit(f"{error.url}: {error} {error.read().decode(errors='replace')}")
