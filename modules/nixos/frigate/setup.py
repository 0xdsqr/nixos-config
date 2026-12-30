"""Keeps one Frigate login in step with agenix, through Frigate's local API."""

import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

# Frigate trusts this port as an admin. It only listens on this machine.
URL = "http://127.0.0.1:5000/api"


def call(method, path, body=None):
    data = None if body is None else json.dumps(body).encode()
    headers = {"Content-Type": "application/json"}
    request = urllib.request.Request(URL + path, data, headers, method=method)
    with urllib.request.urlopen(request, timeout=30) as response:
        text = response.read()
    return json.loads(text) if text else None


def users():
    for _ in range(90):
        try:
            return {user["username"]: user["role"] for user in call("GET", "/users")}
        except (OSError, ValueError) as error:
            problem = error
            time.sleep(2)
    sys.exit(f"Gave up waiting for Frigate: {problem}")


def password_works(username, password):
    try:
        call("POST", "/login", {"user": username, "password": password})
    except urllib.error.HTTPError as error:
        if error.code == 401:
            return False
        raise
    return True


def main():
    username = sys.argv[1]
    password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().strip()

    if username not in users():
        # Frigate's own admin cannot be deleted, and its first password is in
        # the logs. Replace that with one nobody knows.
        call("PUT", "/users/admin/password", {"password": secrets.token_urlsafe(32)})
        call("POST", "/users", {"username": username, "password": password, "role": "admin"})
        print(f"Created the login {username}")
    elif not password_works(username, password):
        call("PUT", f"/users/{username}/password", {"password": password})
        print(f"Changed the password of {username}")


try:
    main()
except urllib.error.HTTPError as error:
    sys.exit(f"{error.url}: {error} {error.read().decode(errors='replace')}")
