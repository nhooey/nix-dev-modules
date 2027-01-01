from packaging.version import Version


def parse_version(raw: str) -> Version:
    return Version(raw)
