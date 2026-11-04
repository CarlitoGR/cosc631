"""Rebuild index.html so its embedded copy of convoy_plan.pl matches the file on disk.

Run after editing convoy_plan.pl:  python build_index.py
"""

from pathlib import Path

HERE = Path(__file__).resolve().parent
START = '<script type="text/x-prolog" id="pl-embedded">'
END = "</script><!-- /pl-embedded -->"


def main() -> None:
    source = (HERE / "convoy_plan.pl").read_text(encoding="utf-8")
    if "</script" in source.lower():
        raise SystemExit("convoy_plan.pl contains '</script', which would break the embedded copy.")
    index = HERE / "index.html"
    html = index.read_text(encoding="utf-8")
    head, rest = html.split(START, 1)
    _, tail = rest.split(END, 1)
    index.write_text(f"{head}{START}\n{source}{END}{tail}", encoding="utf-8")
    print(f"Embedded {len(source.splitlines())} lines of convoy_plan.pl into index.html")


if __name__ == "__main__":
    main()
