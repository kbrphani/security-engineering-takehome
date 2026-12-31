"""Parse all submission YAML and reject duplicate mapping keys."""
from pathlib import Path

import yaml
from yaml.constructor import ConstructorError


class UniqueKeyLoader(yaml.SafeLoader):
    pass


def construct_mapping(loader, node, deep=False):
    loader.flatten_mapping(node)
    mapping = {}
    for key_node, value_node in node.value:
        key = loader.construct_object(key_node, deep=deep)
        if key in mapping:
            raise ConstructorError(
                "while reading a mapping", node.start_mark,
                f"duplicate key {key!r}", key_node.start_mark,
            )
        mapping[key] = loader.construct_object(value_node, deep=deep)
    return mapping


UniqueKeyLoader.add_constructor(
    yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, construct_mapping
)

paths = sorted(
    path
    for folder in (Path(".github/workflows"), Path("part3-secrets"))
    for path in folder.rglob("*")
    if path.suffix in {".yaml", ".yml"} and ".terraform" not in path.parts
)
for path in paths:
    with path.open(encoding="utf-8") as source:
        for document in yaml.load_all(source, Loader=UniqueKeyLoader):
            if not isinstance(document, dict):
                raise ValueError(f"{path} must contain a YAML mapping")
            if path.parent.name in {"argocd", "k8s"} and path.name != "reloader-values.yaml":
                metadata = document.get("metadata", {})
                if not metadata.get("name") or not document.get("apiVersion") or not document.get("kind"):
                    raise ValueError(f"{path} needs apiVersion, kind and metadata.name")
    print(f"YAML OK: {path}")
