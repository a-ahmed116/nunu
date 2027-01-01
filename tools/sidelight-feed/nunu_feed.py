#!/usr/bin/env python3
import argparse
import contextlib
import fcntl
import getpass
import hashlib
import http.client
import http.server
import json
import os
import plistlib
import re
import shutil
import ssl
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
import zlib
from pathlib import Path
from xml.parsers.expat import ExpatError

REPO = "a-ahmed116/nunu"
BRANCH = "mobile-app"
ARTIFACT = "Nunu-ipa"
BUNDLE_ID = "dev.amrdarwish.nunu"
HTTPS_HOST = "127.0.0.1"
HTTPS_PORT = 8443
AUTHORITY = f"{HTTPS_HOST}:{HTTPS_PORT}"
MAX_BYTES = 300 * 1024 * 1024
MAX_PLIST_BYTES = 1024 * 1024
API = f"https://api.github.com/repos/{REPO}/actions/artifacts"
LISTING = f"{API}?name={ARTIFACT}&per_page=30"
VERSION_PATTERN = r"\d+(\.\d+)*"
SERVED_PATTERN = r"/(source\.json|Nunu-\d+(\.\d+)*-\d+\.ipa)"
OPENSSL = "/usr/bin/openssl"
WEB_UNIT = "nunu-feed-web.service"
TRUSTED = Path("/usr/local/share/ca-certificates/nunu-feed-local.crt")
TRUST_BUNDLE = Path("/etc/ssl/certs/ca-certificates.crt")


def base_dir(variable, fallback):
    return Path(os.environ.get(variable) or Path.home() / fallback)


DATA_HOME = base_dir("XDG_DATA_HOME", ".local/share")
CONFIG_HOME = base_dir("XDG_CONFIG_HOME", ".config")
DATA = DATA_HOME / "nunu-feed"
PUBLIC = DATA / "public"
STATE = DATA / "state.json"
LOCK = DATA / "run.lock"
INSTALLED = DATA / "nunu_feed.py"
CONFIG = CONFIG_HOME / "nunu-feed"
TOKEN = CONFIG / "token"
TLS = CONFIG / "tls"
UNITS = CONFIG_HOME / "systemd" / "user"

CA_CONFIG = """[req]
distinguished_name = subject
prompt = no
x509_extensions = extensions
[subject]
CN = Nunu feed local CA
[extensions]
basicConstraints = critical,CA:TRUE,pathlen:0
keyUsage = critical,keyCertSign
nameConstraints = critical,permitted;IP:127.0.0.1/255.255.255.255,permitted;DNS:localhost
subjectKeyIdentifier = hash
"""
SERVER_CONFIG = """[req]
distinguished_name = subject
prompt = no
[subject]
CN = Nunu feed
"""
SERVER_EXTENSIONS = """basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = serverAuth
subjectAltName = IP:127.0.0.1
authorityKeyIdentifier = keyid
subjectKeyIdentifier = hash
"""


class Failure(Exception):
    pass


class HttpsRedirectWithoutToken(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, new_url):
        if not new_url.lower().startswith("https://"):
            raise Failure("refused a redirect to a non-https address")
        redirected = super().redirect_request(request, response, code, message, headers, new_url)
        if redirected:
            redirected.remove_header("Authorization")
        return redirected


def github_open(url, token):
    request = urllib.request.Request(url, headers={
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "nunu-feed",
    })
    return urllib.request.build_opener(HttpsRedirectWithoutToken).open(request, timeout=30)


def checked_token(token):
    if not re.fullmatch(r"[A-Za-z0-9_]+", token):
        raise Failure("the GitHub token has unexpected characters")
    return token


def load_state():
    return json.loads(STATE.read_text()) if STATE.exists() else {}


def write_json(path, content, mode):
    handle, temporary = tempfile.mkstemp(dir=DATA)
    try:
        with os.fdopen(handle, "w") as stream:
            json.dump(content, stream, indent=2)
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def save_state(state):
    write_json(STATE, state, 0o600)


def make_data_dirs():
    PUBLIC.mkdir(parents=True, exist_ok=True)
    PUBLIC.chmod(0o755)


@contextlib.contextmanager
def run_lock(wait):
    with LOCK.open("w") as stream:
        try:
            fcntl.flock(stream, fcntl.LOCK_EX if wait else fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            yield False
            return
        yield True


def copy_limited(source, target_path):
    digest = hashlib.sha256()
    size = 0
    with open(target_path, "wb") as target:
        while chunk := source.read(1024 * 1024):
            size += len(chunk)
            if size > MAX_BYTES:
                raise Failure("the download is larger than the size limit")
            digest.update(chunk)
            target.write(chunk)
    return size, digest.hexdigest()


def newest_artifact(token):
    with github_open(LISTING, token) as response:
        artifacts = json.load(response)["artifacts"]
    trusted = []
    for artifact in artifacts:
        run = artifact.get("workflow_run") or {}
        if (artifact.get("expired") is False
                and run.get("head_branch") == BRANCH
                and run.get("repository_id") is not None
                and run.get("head_repository_id") == run.get("repository_id")):
            trusted.append(artifact)
    return max(trusted, key=lambda artifact: artifact["created_at"], default=None)


def read_ipa_info(ipa_path):
    with zipfile.ZipFile(ipa_path) as ipa:
        plists = [entry for entry in ipa.infolist()
                  if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", entry.filename)]
        if len(plists) != 1 or plists[0].file_size > MAX_PLIST_BYTES:
            raise Failure("the ipa does not have exactly one app Info.plist of a sane size")
        info = plistlib.loads(ipa.read(plists[0]))
    if not isinstance(info, dict) or info.get("CFBundleIdentifier") != BUNDLE_ID:
        raise Failure("the ipa has an unexpected bundle identifier")
    for key, pattern in (("CFBundleShortVersionString", VERSION_PATTERN),
                         ("CFBundleVersion", r"\d+"),
                         ("MinimumOSVersion", VERSION_PATTERN)):
        if not re.fullmatch(pattern, str(info.get(key, "")), re.ASCII):
            raise Failure(f"the ipa has an invalid {key}")
    return str(info["CFBundleShortVersionString"]), str(info["CFBundleVersion"]), str(info["MinimumOSVersion"])


def release_order(version, build):
    return tuple(map(int, version.split("."))), int(build)


def source_url(name="source.json"):
    return f"https://{AUTHORITY}/{name}"


def publish(artifact, token, state):
    artifact_id = int(artifact["id"])
    for leftover in DATA.glob("download-*"):
        shutil.rmtree(leftover, ignore_errors=True)
    with tempfile.TemporaryDirectory(dir=DATA, prefix="download-") as work:
        archive_path, ipa_path = Path(work, "artifact.zip"), Path(work, "Nunu.ipa")
        with github_open(f"{API}/{artifact_id}/zip", token) as response:
            _, archive_digest = copy_limited(response, archive_path)
        if artifact.get("digest") != f"sha256:{archive_digest}":
            raise Failure("the artifact digest is missing or does not match the download")
        with zipfile.ZipFile(archive_path) as archive:
            if [entry.filename for entry in archive.infolist()] != ["Nunu.ipa"]:
                raise Failure("the artifact must contain only Nunu.ipa")
            with archive.open("Nunu.ipa") as member:
                size, ipa_digest = copy_limited(member, ipa_path)
        version, build, minimum_os = read_ipa_info(ipa_path)
        if "version" in state and release_order(version, build) <= release_order(state["version"], state["build"]):
            state["artifact_id"] = artifact_id
            save_state(state)
            print(f"build {build} is not newer, skipped")
            return
        name = f"Nunu-{version}-{build}.ipa"
        previous_name = f"Nunu-{state.get('version')}-{state.get('build')}.ipa"
        ipa_path.chmod(0o644)
        os.replace(ipa_path, PUBLIC / name)
    release = {"version": version, "buildVersion": build, "date": artifact["created_at"], "size": size,
               "sha256": ipa_digest, "minOSVersion": minimum_os, "downloadURL": source_url(name)}
    app = {"name": "Nunu", "bundleIdentifier": BUNDLE_ID, "developerName": "Nunu", "platform": "ios",
           "versions": [release]}
    write_json(PUBLIC / "source.json",
               {"name": "Nunu", "identifier": f"{BUNDLE_ID}.feed", "apps": [app]}, 0o644)
    state.update(artifact_id=artifact_id, version=version, build=build, restart_pending=True)
    save_state(state)
    for old in PUBLIC.glob("Nunu-*.ipa"):
        if old.name not in (name, previous_name):
            old.unlink()
    print(f"published {version} build {build}")


def sidelight_running():
    for process in Path("/proc").glob("[0-9]*"):
        with contextlib.suppress(OSError):
            program = os.readlink(process / "exe").removesuffix(" (deleted)")
            if process.stat().st_uid == os.getuid() and Path(program).name == "sidelight":
                return True
    return False


def wait_for_sidelight(running, seconds, interval):
    deadline = time.monotonic() + seconds
    while sidelight_running() != running:
        if time.monotonic() >= deadline:
            return False
        time.sleep(interval)
    return True


def restart_sidelight(sidelight):
    agreed = subprocess.run([sidelight, "--quit-running"], timeout=60).returncode == 0
    if not agreed and sidelight_running():
        raise Failure("Sidelight is running but did not accept the quit request")
    if not wait_for_sidelight(False, 15 * 60, 2):
        raise Failure("Sidelight did not quit within 15 minutes")
    subprocess.run(["systemd-run", "--user", "--collect", "--quiet", f"--unit=nunu-sidelight-{int(time.time())}",
                    sidelight, "--tray"], check=True, timeout=60)
    if not wait_for_sidelight(True, 30, 1):
        raise Failure("Sidelight did not start")


def fetch_and_restart(restart_allowed):
    state = load_state()
    if "sidelight" not in state:
        raise Failure("not set up yet, run setup first")
    token = checked_token(TOKEN.read_text().strip())
    artifact = newest_artifact(token)
    if artifact is None:
        print("no usable build found")
    elif int(artifact["id"]) != state.get("artifact_id"):
        publish(artifact, token, state)
    if not state.get("restart_pending"):
        return
    if not restart_allowed or os.environ.get("NUNU_FEED_NO_RESTART") == "1":
        print("restart skipped")
        return
    restart_sidelight(state["sidelight"])
    state["restart_pending"] = False
    save_state(state)
    print("Sidelight restarted")


def run():
    make_data_dirs()
    with run_lock(wait=False) as locked:
        if locked:
            fetch_and_restart(restart_allowed=True)


def find_sidelight():
    override = os.environ.get("NUNU_SIDELIGHT")
    candidates = [override] if override else ["~/Applications/Sidelight.appimage", "~/Sidelight-linux-x86_64.appimage"]
    for candidate in candidates:
        path = Path(candidate).expanduser().absolute()
        if path.is_file() and os.access(path, os.X_OK):
            return str(path)
    raise Failure("Sidelight was not found as an executable file, set NUNU_SIDELIGHT to its path")


def make_config_dir():
    CONFIG.mkdir(parents=True, exist_ok=True)
    CONFIG.chmod(0o700)


def ensure_token():
    if TOKEN.exists():
        return
    token = checked_token(getpass.getpass("Paste the GitHub token (it stays hidden): ").strip())
    with github_open(LISTING, token) as response:
        json.load(response)["artifacts"]
    make_config_dir()
    with os.fdopen(os.open(TOKEN, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as stream:
        stream.write(token + "\n")


def openssl(work, *arguments):
    result = subprocess.run([OPENSSL, *arguments], cwd=work, capture_output=True, text=True, timeout=60)
    if result.returncode:
        raise Failure(f"openssl failed: {' '.join(result.stderr.split())}")


def ensure_certificate():
    modes = {"ca.crt": 0o644, "server.pem": 0o644, "server.key": 0o600}
    if all((TLS / name).is_file() for name in modes):
        return
    make_config_dir()
    TLS.mkdir(exist_ok=True)
    TLS.chmod(0o700)
    new_key = ("-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-sha256")
    with tempfile.TemporaryDirectory(dir=TLS) as work:
        for name, content in (("ca.cnf", CA_CONFIG), ("server.cnf", SERVER_CONFIG), ("server.ext", SERVER_EXTENSIONS)):
            Path(work, name).write_text(content)
        openssl(work, "req", "-x509", *new_key, "-config", "ca.cnf", "-days", "3650",
                "-keyout", "ca.key", "-out", "ca.crt")
        openssl(work, "req", "-new", *new_key, "-config", "server.cnf", "-keyout", "server.key", "-out", "server.csr")
        openssl(work, "x509", "-req", "-sha256", "-in", "server.csr", "-CA", "ca.crt", "-CAkey", "ca.key",
                "-CAcreateserial", "-days", "3650", "-extfile", "server.ext", "-out", "server.pem")
        for name, mode in modes.items():
            Path(work, name).chmod(mode)
            os.replace(Path(work, name), TLS / name)
    print("The certificate authority's private key was deleted, so nobody can sign another certificate with it.")


def find_certificate_updater():
    updater = shutil.which("update-ca-certificates") or shutil.which("update-ca-certificates", path="/usr/sbin")
    if not updater:
        raise Failure("required program is missing: update-ca-certificates")
    return updater


def run_as_root(*command):
    print("Running: sudo", " ".join(command))
    code = subprocess.run(["sudo", *command]).returncode
    if code:
        raise Failure(f"sudo {Path(command[0]).name} failed with exit code {code}")


def trust_certificate():
    certificate = TLS / "ca.crt"
    content = certificate.read_bytes()
    if (TRUSTED.is_file() and TRUSTED.read_bytes() == content
            and TRUST_BUNDLE.is_file() and content.strip() in TRUST_BUNDLE.read_bytes()):
        return
    run_as_root("install", "-m", "0644", str(certificate), str(TRUSTED))
    run_as_root(find_certificate_updater())


class FeedHandler(http.server.BaseHTTPRequestHandler):
    timeout = 30

    def do_GET(self):
        self.serve_file(with_body=True)

    def do_HEAD(self):
        self.serve_file(with_body=False)

    def serve_file(self, with_body):
        if self.headers.get_all("Host") != [AUTHORITY]:
            self.send_error(403)
            return
        if not re.fullmatch(SERVED_PATTERN, self.path, re.ASCII):
            self.send_error(404)
            return
        try:
            stream = open(PUBLIC / self.path[1:], "rb")
        except OSError:
            self.send_error(404)
            return
        with stream:
            self.send_response(200)
            self.send_header("Content-Type", "application/json" if self.path.endswith(".json")
                             else "application/octet-stream")
            self.send_header("Content-Length", str(os.fstat(stream.fileno()).st_size))
            self.end_headers()
            if with_body:
                shutil.copyfileobj(stream, self.wfile)

    def log_message(self, *arguments):
        pass


class FeedServer(http.server.ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        if not isinstance(sys.exc_info()[1], OSError):
            super().handle_error(request, client_address)


def serve():
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.load_cert_chain(TLS / "server.pem", TLS / "server.key")
    with FeedServer((HTTPS_HOST, HTTPS_PORT), FeedHandler) as server:
        server.socket = context.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
        server.serve_forever()


def systemd_quote(text):
    escaped = str(text).replace("\\", "\\\\").replace('"', '\\"').replace("%", "%%")
    return f'"{escaped}"'


def write_units():
    UNITS.mkdir(parents=True, exist_ok=True)
    command = " ".join(systemd_quote(part).replace("$", "$$") for part in ("/usr/bin/python3", INSTALLED))
    environment = "".join(f"Environment={systemd_quote(f'{name}={value}')}\n" for name, value in
                          (("XDG_DATA_HOME", DATA_HOME), ("XDG_CONFIG_HOME", CONFIG_HOME)))
    (UNITS / WEB_UNIT).write_text(
        "[Unit]\nDescription=Serve the Nunu feed on this computer only\n\n"
        f"[Service]\nType=simple\n{environment}ExecStart={command} serve\n"
        "Restart=always\nRestartSec=5\nNoNewPrivileges=yes\n\n[Install]\nWantedBy=default.target\n")
    (UNITS / "nunu-feed.service").write_text(
        "[Unit]\nDescription=Fetch the newest Nunu iPhone build\n\n"
        f"[Service]\nType=oneshot\n{environment}ExecStart={command} run\nTimeoutStartSec=30min\n")
    (UNITS / "nunu-feed.timer").write_text(
        "[Unit]\nDescription=Check for new Nunu builds\n\n"
        "[Timer]\nOnActiveSec=1min\nOnUnitInactiveSec=3min\n\n[Install]\nWantedBy=timers.target\n")


def systemctl(*arguments, check=True):
    subprocess.run(["systemctl", "--user", *arguments], check=check, timeout=60)


def check_source_opens():
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}),
                                         urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    url = source_url()
    expected = (PUBLIC / "source.json").read_bytes()
    deadline = time.monotonic() + 60
    while True:
        with contextlib.suppress(OSError, http.client.HTTPException):
            with opener.open(url, timeout=15) as response:
                if response.read(len(expected) + 1) == expected:
                    return
        if time.monotonic() >= deadline:
            raise Failure(f"{url} did not return the local source.json within 60 seconds")
        time.sleep(3)


def refuse_root():
    if os.getuid() == 0:
        raise Failure("run this as your desktop user, not as root")


def setup():
    refuse_root()
    if not os.access(OPENSSL, os.X_OK):
        raise Failure(f"required program is missing: {OPENSSL}")
    for program in ("systemctl", "systemd-run", "sudo"):
        if not shutil.which(program):
            raise Failure(f"required program is missing: {program}")
    find_certificate_updater()
    sidelight = find_sidelight()
    ensure_token()
    ensure_certificate()
    trust_certificate()
    make_data_dirs()
    with run_lock(wait=True):
        save_state({**load_state(), "sidelight": sidelight})
        if not (INSTALLED.exists() and INSTALLED.samefile(__file__)):
            shutil.copyfile(__file__, INSTALLED)
        INSTALLED.chmod(0o755)
        write_units()
        fetch_and_restart(restart_allowed=False)
        if not (PUBLIC / "source.json").exists():
            raise Failure("no build has been published yet, run setup again once a build exists")
        systemctl("daemon-reload")
        systemctl("enable", WEB_UNIT)
        systemctl("restart", WEB_UNIT)
        check_source_opens()
        save_state({**load_state(), "restart_pending": False})
    systemctl("enable", "--now", "nunu-feed.timer")
    print(f"\nSource link: {source_url()}\n"
          "For each iPhone in Sidelight: press \"Paste a link\", paste the link, choose Nunu,\n"
          "leave the \"Updates from\" row and Auto Refresh on, and Install with the same Apple account.")


def remove():
    refuse_root()
    if input("Remove the Nunu feed, its token and certificate? Type yes: ").strip() != "yes":
        print("nothing removed")
        return
    updater = find_certificate_updater()
    for unit in ("nunu-feed.timer", WEB_UNIT):
        systemctl("disable", "--now", unit, check=False)
    systemctl("stop", "nunu-feed.service", check=False)
    for unit in ("nunu-feed.timer", "nunu-feed.service", WEB_UNIT):
        (UNITS / unit).unlink(missing_ok=True)
    systemctl("daemon-reload")
    for directory in (DATA, CONFIG):
        if directory.exists():
            shutil.rmtree(directory)
    run_as_root("rm", "-f", str(TRUSTED))
    run_as_root(updater, "--fresh")
    print("Removed. Now delete the GitHub token on github.com.")


def status():
    state = load_state()
    published = f"{state['version']} build {state['build']}" if "version" in state else "nothing yet"
    web = subprocess.run(["systemctl", "--user", "is-active", WEB_UNIT], capture_output=True, text=True, timeout=30)
    print(f"Published: {published}")
    print(f"Source link: {source_url()}")
    print(f"Web service active: {'yes' if web.stdout.strip() == 'active' else 'no'}")
    print(f"Restart pending: {'yes' if state.get('restart_pending') else 'no'}")
    subprocess.run(["journalctl", "--user", "-u", "nunu-feed.service", "-n", "5", "--no-pager"], timeout=30)


def describe(error):
    if isinstance(error, urllib.error.HTTPError):
        hint = f", to replace the token delete {TOKEN} and run setup again" if error.code in (401, 403, 404) else ""
        return f"GitHub request failed with HTTP {error.code}{hint}"
    if isinstance(error, urllib.error.URLError):
        return f"network error: {error.reason}"
    return " ".join(str(error).split()) or type(error).__name__


def main():
    commands = {"setup": setup, "run": run, "serve": serve, "status": status, "remove": remove}
    parser = argparse.ArgumentParser(description="Serve new Nunu iPhone builds to Sidelight from this computer.")
    parser.add_argument("command", choices=commands)
    command = parser.parse_args().command
    sys.stdout.reconfigure(line_buffering=True)
    try:
        commands[command]()
    except (Failure, OSError, ValueError, KeyError, RuntimeError, EOFError, ExpatError, zlib.error,
            http.client.HTTPException, zipfile.BadZipFile, subprocess.SubprocessError) as error:
        sys.exit(f"nunu-feed: {describe(error)}")
    except KeyboardInterrupt:
        sys.exit("nunu-feed: interrupted")


if __name__ == "__main__":
    main()
