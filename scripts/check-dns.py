"""Run the installed v4 provider against synthetic state. No refresh or apply."""
from base64 import b64encode
import json
import os
from pathlib import Path
from shutil import copyfile
from subprocess import run
from tempfile import TemporaryDirectory

edge = Path(__file__).resolve().parents[1] / "part1-cloudflare"
origins = {"api": ("A", "192.0.2.8"), "admin": ("AAAA", "2001:db8::8"),
           "blog": ("CNAME", "clean.example")}
zone = "1" * 32
account = "0" * 32
provider = 'provider["registry.terraform.io/cloudflare/cloudflare"]'
test_keys = {k: b64encode(bytes([i]) * 32).decode() for i, k in enumerate(origins, 1)}
environment = {k: v for k, v in os.environ.items()
               if not k.startswith(("TF_VAR_", "TF_CLI_ARGS", "CLOUDFLARE_", "TF_WORKSPACE"))}
environment.update(TF_DATA_DIR=str(edge / ".terraform"), CHECKPOINT_DISABLE="1")


def resource(kind, name, version):
    return dict(mode="managed", type=kind, name=name, provider=provider,
                instances=[], version_for_test=version)


def add(resource, key, **fields):
    resource["instances"].append(dict(index_key=key, schema_version=resource["version_for_test"],
                                      attributes=fields, sensitive_attributes=[]))


def check(folder, label, requested, observed, cname_live):
    records = resource("cloudflare_record", "route", 3)
    tunnels = resource("cloudflare_zero_trust_tunnel_cloudflared", "origin", 0)
    routes, edits, desired = {}, {}, {}
    for i, (key, (kind, old)) in enumerate(origins.items(), 1):
        host = ("www" if key == "blog" else key) + ".learnapp.example"
        rid = str(i) * 32
        uid = f"00000000-0000-4000-8000-{i:012d}"
        target = uid + ".cfargotunnel.com"
        address = kind != "CNAME"
        live = observed if address else cname_live
        active = observed if address else requested
        routes[key] = dict(previous_type=kind, previous_target=old, use_tunnel=requested,
                           address_on_tunnel=observed and address)
        add(tunnels, key, id=uid, name="learnapp-" + key, account_id=account, cname=target,
            config_src="cloudflare", secret=test_keys[key])
        add(records, key, id=rid, name=host, zone_id=zone, hostname=host, proxied=True,
            content=target if live else old, type="CNAME" if live else kind,
            ttl=1, proxiable=True, allow_overwrite=False)
        desired[key] = ("CNAME", target) if active else (kind, old)
        if address and observed != requested:
            edits[key] = dict(record_id=rid, name=host, type="CNAME" if requested else kind,
                              content=target if requested else old, proxied=True, ttl=1)
    variables = dict(zone_id=zone, account_id=account, team_name="example", google_idp_id="test",
                     staff_groups=dict(support="support", marketing="marketing"),
                     private_origins={k: k+".internal" for k in origins},
                     connector_secrets=test_keys, dns_routes=routes)
    for item in (records, tunnels):
        item.pop("version_for_test")
    state = dict(version=4, serial=1, terraform_version="1.12.2", outputs={},
                 lineage="00000000-0000-4000-8000-000000000000", resources=[records, tunnels])
    (folder / "terraform.tfstate").write_text(json.dumps(state))
    (folder / "test.auto.tfvars.json").write_text(json.dumps(variables))

    def terraform(*args):
        return run(["terraform", *args], env=environment, cwd=folder,
                   stdout=-1, check=True).stdout

    terraform("plan", "-refresh=false", "-input=false", "-no-color", "-out=review.plan")
    plan = json.loads(terraform("show", "-json", "review.plan"))
    assert plan["output_changes"]["pending_address_edits"]["after"] == edits, label
    seen = set()
    for item in plan["resource_changes"]:
        diff = item["change"]
        assert "delete" not in diff["actions"], item["address"]
        if item["type"] == "cloudflare_record":
            assert diff["actions"] in (["update"], ["no-op"])
            key = item["index"]
            result = diff["after"]
            assert result["id"] == diff["before"]["id"] and result["proxied"]
            assert (result["type"], result["content"]) == desired[key], label
            seen.add(key)
    assert seen == set(origins)
    print("DNS plan OK:", label, "(A, AAAA, CNAME)")


with TemporaryDirectory() as directory:
    temp = Path(directory)
    for path in [*edge.glob("*.tf"), edge / ".terraform.lock.hcl"]:
        copyfile(path, temp / path.name)
    (temp / "offline.tf").write_text('''provider "cloudflare" {
      api_token = join("", [for i in range(40) : "x"])
      api_hostname = "127.0.0.1:1"
      retries = 0
    }
''')
    check(temp, "baseline", False, False, False)
    check(temp, "request cutover", True, False, False)
    check(temp, "confirm cutover", True, True, True)
    check(temp, "request rollback", False, True, True)
    check(temp, "confirm rollback", False, False, False)
