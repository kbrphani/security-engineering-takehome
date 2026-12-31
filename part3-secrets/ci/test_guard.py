from hashlib import sha256
from pathlib import Path
import unittest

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


if __name__ == "__main__":
    unittest.main()
