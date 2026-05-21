from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter


def build_match_excel(path: Path, match: dict, players: list[dict]) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "TF2 Stats"

    title_fill = PatternFill("solid", fgColor="B85C38")
    header_fill = PatternFill("solid", fgColor="2D2622")
    light_fill = PatternFill("solid", fgColor="F2D2A9")
    white = "FFFFFF"
    border = Border(left=Side(style="thin", color="8A5A3B"), right=Side(style="thin", color="8A5A3B"), top=Side(style="thin", color="8A5A3B"), bottom=Side(style="thin", color="8A5A3B"))

    ws.merge_cells("A1:Q1")
    title = "TF2 StatForge Overall Report" if match.get("map_name") == "Overall" else f"TF2 StatForge Report - {match.get('map_name', '-') }"
    ws["A1"] = title
    ws["A1"].font = Font(bold=True, color=white, size=16)
    ws["A1"].fill = title_fill
    ws["A1"].alignment = Alignment(horizontal="center")

    headers = [
        "Player", "Steam ID", "Teams Played", "Main Class", "Matches", "Kills", "Deaths", "Assists",
        "Headshots", "Accuracy", "Damage", "Healing", "Captures", "Defenses", "Worthy Score", "Title", "Verdict"
    ]
    ws.append([])
    ws.append(headers)
    for cell in ws[3]:
        cell.font = Font(bold=True, color=white)
        cell.fill = header_fill
        cell.border = border
        cell.alignment = Alignment(horizontal="center")

    for player in players:
        ws.append([
            player.get("name", "-"), player.get("steam_id", "-"), player.get("teams_played", player.get("team", "-")),
            player.get("class", "-"), player.get("matches_played", 1), player.get("kills", 0), player.get("deaths", 0),
            player.get("assists", 0), player.get("headshots", 0), f"{player.get('accuracy', 0)}%", player.get("damage", 0),
            player.get("healing", 0), player.get("captures", 0), player.get("defenses", 0), player.get("worthy_score", 0),
            player.get("worthy_title", "-"), player.get("funny_verdict", "-"),
        ])

    for row in ws.iter_rows(min_row=4):
        for cell in row:
            cell.fill = light_fill
            cell.border = border
            cell.alignment = Alignment(horizontal="center")

    for column_cells in ws.columns:
        length = max(len(str(cell.value or "")) for cell in column_cells)
        ws.column_dimensions[get_column_letter(column_cells[0].column)].width = min(length + 4, 42)

    wb.save(path)
