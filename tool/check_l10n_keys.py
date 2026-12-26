"""Check that every shipped ARB has the same message keys as English."""

import json
import pathlib
import sys


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key}")
        result[key] = value
    return result


def messages(path):
    data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_object)
    if not isinstance(data, dict):
        raise ValueError(f"{path.name}: expected a JSON object")
    result = {key: value for key, value in data.items() if not key.startswith("@")}
    if any(not isinstance(value, str) for value in result.values()):
        raise ValueError(f"{path.name}: message values must be strings")
    return set(result)


def main():
    directory = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else (
        pathlib.Path(__file__).resolve().parents[1] / "lib" / "l10n"
    )
    try:
        expected = messages(directory / "app_en.arb")
        files = sorted(directory.glob("app_*.arb"))
        required = {"ar", "de", "en", "es", "fr", "hi", "pt"}
        found = {path.stem.removeprefix("app_") for path in files}
        errors = [f"Missing locale: {locale}" for locale in sorted(required - found)]
        for path in files:
            actual = messages(path)
            for key in sorted(expected - actual):
                errors.append(f"{path.name}: missing {key}")
            for key in sorted(actual - expected):
                errors.append(f"{path.name}: unexpected {key}")
        if errors:
            print("\n".join(errors), file=sys.stderr)
            return 1
        print(f"{len(files)} locales match {len(expected)} English messages")
        return 0
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
