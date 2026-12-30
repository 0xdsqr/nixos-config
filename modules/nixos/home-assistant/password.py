"""Sets the account's password to the one in agenix, before Home Assistant starts."""

import os
import sys
from pathlib import Path

from homeassistant.scripts import auth

config, username = sys.argv[1:]
password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().strip()

# Nothing to change before the first run, setup.py creates the account.
if Path(config, ".storage/auth_provider.homeassistant").exists():
    auth.run(["--config", config, "change_password", username, password])
