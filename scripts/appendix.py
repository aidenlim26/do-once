"""Generate the one-page synthetic source-count appendix."""

from reportlab.lib.colors import HexColor
from reportlab.pdfgen.canvas import Canvas


def appendix(path):
    c = Canvas(str(path), pagesize=(595, 842), invariant=1)
    c.setTitle("Atlas campaign counts, December 2026")

    def text(y, line, size=13, bold=False, green=False, x=54):
        c.setFillColor(HexColor("#00765F" if green else "#122C38"))
        c.setFont("Helvetica-Bold" if bold else "Helvetica", size)
        c.drawString(x, y, line)

    text(765, "ATLAS     /     DECEMBER 2026", 12, True, True)
    text(690, "Campaign counts", 38, True)
    text(649, "The December file records 84 sign-ups across 500 visits.", 15)
    for i, (label, n, note) in enumerate(
        [
            ("Sign-ups", "84", "Registrations during December"),
            ("Unique visitors", "400", "Each visitor counts once for the month"),
            ("Total visits", "500", "Includes repeat visits"),
        ]
    ):
        y = 540 - 100 * i
        text(y, label, 19, True)
        text(y - 26, note)
        text(y, n, 28, True, True, x=451)
    text(212, "How to read the conversion rate", 17, True)
    text(181, "Divide sign-ups by the chosen visitor or visit count, then multiply by 100.")
    text(158, "The rate changes when the denominator changes.")
    text(66, "Synthetic data from campaign.csv, row 2", 11, False, True)
    c.showPage()
    c.save()


if __name__ == "__main__":
    appendix("examples/fixtures/appendix.pdf")
