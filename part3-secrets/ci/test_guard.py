from hashlib import sha256
from pathlib import Path
import unittest
import subprocess
import sys
import tempfile

import yaml

import guard

template = (Path(__file__).resolve().parents[1] / "k8s/workload.yaml.in").read_text()
ref = guard.REPO + "@sha256:" + sha256(b"synthetic policy test").hexdigest()
valid = "valueFrom: {secretKeyRef: {name: payments, key: token}}"


class Tests(unittest.TestCase):
    def test_literal(self):
        with self.assertRaises(ValueError):
            guard.payments("env: {PSP_LIVE_KEY: demo}")

    def test_reference(self):
        guard.payments("env: {PSP_LIVE_KEY: {" + valid + "}}")
        guard.payments("env: [{name: PSP_LIVE_KEY, " + valid + "}]", rendered=True)

    def test_invalid_values(self):
        for bad in ["env: {}", "env: [{name: PSP_LIVE_KEY, value: demo}]",
                    "env: [{name: PSP_LIVE_KEY, value: demo, " + valid + "}]",
                    "env: {PSP_LIVE_KEY: demo, PSP_LIVE_KEY: {" + valid + "}}"]:
            with self.assertRaises(ValueError):
                guard.payments(bad)

    def test_promotion(self):
        guard.promote(guard.render(template, ref, "staging"), guard.render(template, ref, "production"))

    def test_reject_tag_and_wrong_repository(self):
        for bad in [guard.REPO + ":latest", ref.replace("orders-api", "other"), ref[:-1]]:
            with self.assertRaises(ValueError):
                guard.image(template.replace("__ORDERS_IMAGE__", bad), "production")

    def test_mismatch(self):
        other = guard.REPO + "@sha256:" + sha256(b"different test").hexdigest()
        with self.assertRaises(ValueError):
            guard.promote(guard.render(template, ref, "staging"), guard.render(template, other, "production"))


class ReleaseTests(unittest.TestCase):
    def test_single_production_owner(self):
        argo = Path(__file__).resolve().parents[1] / "argocd"
        apps = list(yaml.safe_load_all((argo / "applications.yaml").read_text()))
        project = yaml.safe_load((argo / "project.yaml").read_text())
        self.assertEqual(len(apps), 2)
        self.assertEqual({a["metadata"]["name"] for a in apps}, {"orders-api", "orders-api-staging"})
        for app in apps:
            spec = app["spec"]
            name = app["metadata"]["name"]
            prod = name == "orders-api"
            self.assertEqual(app["metadata"]["namespace"], "argocd")
            self.assertEqual(spec["project"], "orders")
            self.assertEqual(spec["destination"]["namespace"], "orders" if prod else "orders-staging")
            self.assertEqual(spec["source"]["path"], "apps/orders-api/" + ("production" if prod else "staging"))
            self.assertEqual(spec["syncPolicy"]["automated"],
                             {"enabled": False, "prune": False, "selfHeal": False})
            self.assertIn("FailOnSharedResource=true", spec["syncPolicy"]["syncOptions"])
            for role in project["spec"]["roles"]:
                actions = {p.split(", ")[3] for p in role["policies"]
                           if p.endswith(", orders/" + name + ", allow")}
                expected = {"get"} if prod and role["name"] == "developers" else {"get", "sync", "rollback"}
                self.assertEqual(actions, expected)

    def test_git_changes(self):
        candidate = guard.REPO + "@sha256:" + sha256(b"candidate").hexdigest()
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)

            def git(*args):
                return subprocess.check_output(["git", "-c", "user.name=Test",
                    "-c", "user.email=test@example.invalid", *args], cwd=root, text=True).strip()

            def write(env, digest, replicas=3):
                path = root / "apps/orders-api" / env / "workload.yaml"
                path.parent.mkdir(parents=True, exist_ok=True)
                data = guard.render(template, digest, env)
                path.write_text(data.replace("replicas: 3", "replicas: " + str(replicas)))

            def commit():
                git("add", ".")
                git("commit", "-qm", "synthetic change")
                return git("rev-parse", "HEAD")

            def verify(base, accepted):
                result = subprocess.run([sys.executable, guard.__file__, "review", base],
                                        cwd=root, capture_output=True, text=True)
                self.assertEqual(result.returncode == 0, accepted, result.stderr)
                if accepted:
                    self.assertEqual(result.stdout.strip(), "build=false")

            git("init", "-q")
            write("production", ref)
            write("staging", ref)
            first = commit()
            write("production", ref, 4)
            same = commit()
            verify(first, True)
            write("staging", candidate)
            ahead = commit()
            verify(same, True)
            write("production", ref, 5)
            scaled = commit()
            verify(ahead, True)
            write("production", candidate, 5)
            promoted = commit()
            verify(scaled, True)
            write("staging", ref)
            write("production", ref, 5)
            commit()
            verify(promoted, False)


if __name__ == "__main__":
    unittest.main()
