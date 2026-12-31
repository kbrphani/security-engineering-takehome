"""Offline policy checks. Do not print parsed YAML or credentials on error."""
import argparse
from pathlib import Path
import re
import subprocess
import sys

import yaml

REPO = "111122223333.dkr.ecr.eu-west-1.amazonaws.com/orders-api"
ENVIRONMENTS = {"staging": "orders-staging", "production": "orders"}
KEY = "PSP_LIVE_KEY"


class Strict(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        data = super().construct_mapping(node, deep)
        if len(data) != len(node.value):
            raise ValueError("duplicate keys")
        return data


def require(condition, msg):
    if not condition:
        raise ValueError(msg)


def documents(text):
    docs = [d for d in yaml.load_all(text, Loader=Strict) if d is not None]
    require(docs and all(isinstance(d, dict) for d in docs), "missing YAML object")
    return docs


def reference(value):
    if not isinstance(value, dict) or set(value) != {"valueFrom"}:
        return False
    source = value["valueFrom"]
    if not isinstance(source, dict) or set(source) != {"secretKeyRef"}:
        return False
    ref = source["secretKeyRef"]
    return (isinstance(ref, dict) and set(ref) == {"name", "key"} and
            all(isinstance(v, str) and v.strip() for v in ref.values()))


def payments(text, rendered=False):
    found = 0

    def visit(obj):
        nonlocal found
        if isinstance(obj, list):
            for item in obj:
                visit(item)
        if isinstance(obj, dict):
            for name, value in obj.items():
                if name == KEY:
                    require(not rendered and reference(value), "literal payment key")
                    found += 1
                elif name == "name" and value == KEY:
                    require(reference({k: v for k, v in obj.items() if k != "name"}),
                            "invalid payment reference")
                    found += 1
                else:
                    visit(value)
    visit(documents(text))
    require(found > 0, "missing payment reference")


def image(text, env):
    docs = documents(text)
    require(sorted(d["kind"] for d in docs) == ["Deployment", "PodDisruptionBudget"],
            "expected only the Deployment and disruption budget")
    deployments = [d for d in docs if d["kind"] == "Deployment"]
    require(len(deployments) == 1, "expected one Orders deployment")
    deploy = deployments[0]
    require(deploy["metadata"]["namespace"] == ENVIRONMENTS[env] and
            deploy["metadata"]["name"] == "orders-api", "wrong workload")
    spec = deploy["spec"]["template"]["spec"]
    containers = spec["containers"]
    require(len(containers) == 1 and containers[0]["name"] == "orders-api" and
            not spec.get("initContainers"), "unexpected container")
    ref = containers[0]["image"]
    require(re.fullmatch(re.escape(REPO) + r"@sha256:[0-9a-f]{64}", ref),
            "require immutable Orders digest")
    return ref


def render(template, ref, env):
    require(template.count("__ORDERS_IMAGE__") == 1, "invalid template")
    require(re.fullmatch(re.escape(REPO) + r"@sha256:[0-9a-f]{64}", ref), "invalid reference")
    text = template.replace("__ORDERS_IMAGE__", ref).replace(
        "namespace: orders\n", "namespace: " + ENVIRONMENTS[env] + "\n")
    require(image(text, env) == ref, "render failed")
    return text


def promote(old_stage, new_prod):
    require(image(old_stage, "staging") == image(new_prod, "production"),
            "production must match previously reviewed staging")


def review(base):
    require(re.fullmatch("[0-9a-f]{40}", base) and base != "0" * 40, "invalid base")
    stage = "apps/orders-api/staging/workload.yaml"
    production = "apps/orders-api/production/workload.yaml"
    for env, path in zip(("staging", "production"), (stage, production)):
        release = Path(path)
        require({item for item in release.parent.rglob("*")
                 if item.suffix.lower() in {".yaml", ".yml", ".json"}} == {release},
                "unexpected manifests in Orders release path")
        image(release.read_text(), env)
    changed = subprocess.check_output(["git", "diff", "--name-only", "-z", base, "HEAD"]).split(b"\0")
    if production.encode() in changed:
        current = Path(production).read_text()
        prior = subprocess.check_output(["git", "show", base + ":" + production], text=True)
        if image(prior, "production") != image(current, "production"):
            previous = subprocess.check_output(["git", "show", base + ":" + stage], text=True)
            promote(previous, current)
    print("build=" + str(any(p.startswith(b"services/orders-api/") for p in changed)).lower())


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("render")
    p.add_argument("env", choices=ENVIRONMENTS)
    p.add_argument("ref")
    p.add_argument("template", type=Path)
    sub.add_parser("review").add_argument("base")
    p = sub.add_parser("payments")
    p.add_argument("file", type=Path)
    p.add_argument("--rendered", action="store_true")
    args = parser.parse_args()
    try:
        if args.command == "render":
            sys.stdout.write(render(args.template.read_text(), args.ref, args.env))
        elif args.command == "review":
            review(args.base)
        else:
            payments(args.file.read_text(), args.rendered)
    except Exception:
        sys.exit("Rejected " + args.command + " input. Verify keys, paths and required references privately.")
