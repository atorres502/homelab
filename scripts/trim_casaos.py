"""Strip CasaOS app-store metadata from exported compose files.

CasaOS embeds the full app-store listing (descriptions, tips and screenshots in
~15 languages) in every installed app's compose file. That text is roughly 85% of
each file and none of it affects how the container runs. This keeps only the
x-casaos keys the dashboard needs to show and link to the app.

Usage: python3 trim_casaos.py FILE [FILE ...]   (files are rewritten in place)
"""

import sys

import yaml

KEEP_APP_KEYS = ("main", "category", "index", "port_map", "scheme")


def trim(doc):
    for service in doc.get("services", {}).values():
        service.pop("x-casaos", None)  # per-field help text for the install form

    meta = doc.get("x-casaos")
    if meta:
        trimmed = {k: meta[k] for k in KEEP_APP_KEYS if meta.get(k) not in (None, "")}
        title = (meta.get("title") or {}).get("en_US")
        if title:
            trimmed["title"] = {"en_US": title}
        doc["x-casaos"] = trimmed
    return doc


def main(paths):
    for path in paths:
        with open(path, encoding="utf-8") as f:
            doc = yaml.safe_load(f)
        with open(path, "w", encoding="utf-8") as f:
            yaml.safe_dump(trim(doc), f, sort_keys=False, allow_unicode=True, width=1000)


if __name__ == "__main__":
    main(sys.argv[1:])
