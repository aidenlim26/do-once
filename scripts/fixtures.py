"""Mutate only the bundled synthetic seed. Never edit user files."""

import io
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

EXAMPLES = Path(__file__).resolve().parents[1] / "examples"


def deck(rate="24.0%", variant=""):
    if not re.fullmatch(r"\d{1,4}(?:\.\d{1,4})?%", rate):
        raise ValueError("invalid fixture rate")
    buf = io.BytesIO()
    with ZipFile(EXAMPLES / "fixtures/atlas.pptx") as src:
        parts = {p: src.read(p) for p in src.namelist()}
    slide = "ppt/slides/slide7.xml"
    ppt = "ppt/presentation.xml"
    parts[slide] = parts[slide].replace(b"24.0%", rate.encode())
    if variant == "reordered":
        ids = re.findall(b"<p:sldId [^>]+/>", parts[ppt])
        assert len(ids) == 7
        parts[ppt] = parts[ppt].replace(b"".join(ids), ids[-1] + b"".join(ids[:-1]))
    if variant == "duplicate":
        parts[slide] = parts[slide].replace(
            b"The appendix lists the source counts for December.", b"Conversion rate 99.0%"
        )
    if variant == "image":
        # A real rasterised slide with no selectable rate. Keep its editable heading.
        image = (EXAMPLES / "fixtures/rate.png").read_bytes()
        parts["ppt/media/rate.png"] = image
        types = parts["[Content_Types].xml"]
        if b'Extension="png"' not in types:
            parts["[Content_Types].xml"] = types.replace(
                b"</Types>", b'<Default Extension="png" ContentType="image/png"/></Types>'
            )
        rel = "ppt/slides/_rels/slide7.xml.rels"
        parts[rel] = parts[rel].replace(
            b"</Relationships>",
            b'<Relationship Id="rIdImage" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/rate.png"/></Relationships>',
        )
        pic = b'<p:pic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><p:nvPicPr><p:cNvPr id="20" name="Screenshot"/><p:cNvPicPr/><p:nvPr/></p:nvPicPr><p:blipFill><a:blip xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:embed="rIdImage"/><a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="12192000" cy="6858000"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>'
        parts[slide] = (
            parts[slide]
            .replace(b"Conversion rate " + rate.encode(), b"")
            .replace(b"</p:spTree>", pic + b"</p:spTree>")
        )
    with ZipFile(buf, "w", ZIP_DEFLATED) as dst:
        for path, content in parts.items():
            dst.writestr(path, content)
    return buf.getvalue()


def build(directory, rate="24.0%"):
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=False)
    files = {
        "delivery.json": (EXAMPLES / "delivery.json").read_bytes(),
        "campaign.csv": (EXAMPLES / "campaign.csv").read_bytes(),
        "Reports/Atlas_2026-12_Performance.pptx": deck(rate),
        "Supporting/Appendix.pdf": (EXAMPLES / "fixtures/appendix.pdf").read_bytes(),
    }
    for name, data in files.items():
        path = directory / name
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(data)
    return directory


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("directory")
    parser.add_argument("--rate", default="24.0%")
    args = parser.parse_args()
    print(build(args.directory, args.rate))
