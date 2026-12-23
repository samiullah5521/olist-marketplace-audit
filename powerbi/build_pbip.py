"""
Builds the Power BI project (PBIP) for the Olist marketplace audit.

Writes, inside powerbi/project/:
  - olist_marketplace_audit.SemanticModel/definition/  (TMDL: tables, measures, relationships)
  - olist_marketplace_audit.Report/definition/pages/   (PBIR: 6 report pages)

The project shell (pbip, .platform, theme, report.json) was created once by
Power BI Desktop ("Save as > Power BI project"); this script only replaces the
model tables and the pages. Close Power BI Desktop before running it.

Data: the saved tables in schema rpt (scripts/05_reporting/04_materialize_reporting_tables.sql).
Run: python -I build_pbip.py
"""
import json
import shutil
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent / "project"
SM = ROOT / "olist_marketplace_audit.SemanticModel" / "definition"
RP = ROOT / "olist_marketplace_audit.Report" / "definition"

SERVER = r"LAPTOP-JKLQEVCC\SQLEXPRESS"
DATABASE = "Automated E-Commerce Executive & Margin Command Center"


def tag(*parts):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, "olist/" + "/".join(parts)))


def q(name):
    """Quote a TMDL object name when needed."""
    if all(c.isalnum() or c == "_" for c in name):
        return name
    return "'" + name.replace("'", "''") + "'"


# ---------------------------------------------------------------- semantic model
def sql_source(item):
    return [
        "let",
        f'    Source = Sql.Database("{SERVER}", "{DATABASE}"),',
        f'    Data = Source{{[Schema="rpt",Item="{item}"]}}[Data]',
        "in",
        "    Data",
    ]


# column: (name, dataType, formatString or None, hidden)
TABLES = {
    "orders": ("fact_orders", [
        ("order_id", "string", None, True), ("customer_unique_id", "string", None, True),
        ("customer_state", "string", None, False), ("order_status", "string", None, False),
        ("purchased_at", "dateTime", "General Date", True), ("purchase_date", "dateTime", "Short Date", True),
        ("purchase_hour", "int64", "0", False), ("product_gmv", "double", "#,0.00", False),
        ("freight_charged", "double", "#,0.00", False), ("items", "int64", "0", False),
        ("sellers", "int64", "0", False), ("is_multi_seller", "int64", "0", False),
        ("main_category", "string", None, False), ("is_delivered", "int64", "0", False),
        ("delivery_days", "double", "0.0", False), ("promised_days", "int64", "0", False),
        ("days_vs_estimate", "int64", "0", False), ("is_late", "int64", "0", False),
        ("seller_missed_deadline", "int64", "0", False), ("review_score", "double", "0.00", False),
        ("is_negative_review", "int64", "0", False), ("installments", "int64", "0", False),
        ("paid_by_card", "int64", "0", False), ("is_first_order", "int64", "0", False),
        ("customer_order_no", "int64", "0", False), ("cohort_month", "dateTime", "mmm yyyy", False),
    ]),
    "items": ("fact_items", [
        ("order_id", "string", None, True), ("order_item_id", "int64", "0", True),
        ("product_id", "string", None, True), ("seller_id", "string", None, True),
        ("category", "string", None, False), ("price", "double", "#,0.00", False),
        ("freight_charged", "double", "#,0.00", False), ("freight_over_price", "int64", "0", False),
        ("weight_kg", "double", "0.000", False), ("seller_state", "string", None, False),
        ("customer_state", "string", None, False), ("is_same_state", "int64", "0", False),
    ]),
    "customer_rfm": ("dim_customer_rfm", [
        ("customer_unique_id", "string", None, True), ("orders", "int64", "0", False),
        ("monetary", "double", "#,0.00", False), ("first_purchase", "dateTime", "Short Date", False),
        ("last_purchase", "dateTime", "Short Date", False), ("recency_days", "int64", "0", False),
        ("avg_review", "double", "0.00", False), ("r_score", "int64", "0", False),
        ("m_score", "int64", "0", False), ("segment", "string", None, False),
    ]),
    "seller_scorecard": ("dim_seller_scorecard", [
        ("seller_id", "string", None, False), ("seller_state", "string", None, False),
        ("orders", "int64", "#,0", False), ("gmv", "double", "#,0", False),
        ("late_orders", "int64", "0", False), ("pct_late", "double", "0.0\\%", False),
        ("pct_missed_deadline", "double", "0.0\\%", False), ("avg_review", "double", "0.00", False),
        ("negative_orders", "int64", "0", False), ("pct_negative", "double", "0.0\\%", False),
        ("tier", "string", None, False),
    ]),
    "cohort_retention": ("fact_cohort_retention", [
        ("cohort_month", "dateTime", "yyyy-mm", False), ("month_k", "int64", "0", False),
        ("cohort_customers", "int64", "#,0", False), ("active_customers", "int64", "#,0", False),
        ("pct_active", "double", "0.00", False),
    ]),
    "negative_reviews": ("fact_negative_reviews", [
        ("review_id", "string", None, True), ("order_id", "string", None, True),
        ("review_score", "int64", "0", False), ("review_date", "dateTime", "Short Date", False),
        ("has_text", "int64", "0", False),
    ]),
    "review_complaints": ("review_complaints", [
        ("review_id", "string", None, True), ("category", "string", None, False),
    ]),
}

CALC_COLUMNS = {
    "orders": [
        ("Delay Bucket", "string", """SWITCH ( TRUE (),
    orders[is_delivered] = 0, "9. Never delivered",
    orders[days_vs_estimate] <= -8, "1. 8+ days early",
    orders[days_vs_estimate] <= -1, "2. 1-7 days early",
    orders[days_vs_estimate] = 0, "3. On the day",
    orders[days_vs_estimate] <= 3, "4. 1-3 days late",
    orders[days_vs_estimate] <= 7, "5. 4-7 days late",
    "6. 8+ days late" )"""),
    ],
}

GMV = "#,0"
PCT = "0.0%"
MEASURES = [
    # (name, expression, format, folder)
    ("Orders", "DISTINCTCOUNT ( orders[order_id] )", "#,0", "Sales"),
    ("Product GMV", "SUM ( orders[product_gmv] )", GMV, "Sales"),
    ("Freight Charged", "SUM ( orders[freight_charged] )", GMV, "Sales"),
    ("Freight % of GMV", "DIVIDE ( [Freight Charged], [Product GMV] )", PCT, "Sales"),
    ("Avg Order GMV", "DIVIDE ( [Product GMV], [Orders] )", "#,0.00", "Sales"),
    ("Customers", "DISTINCTCOUNT ( orders[customer_unique_id] )", "#,0", "Sales"),
    ("GMV LY", "CALCULATE ( [Product GMV], SAMEPERIODLASTYEAR ( 'Date'[Date] ) )", GMV, "Sales"),
    ("GMV per Calendar Day", "DIVIDE ( [Product GMV], COUNTROWS ( 'Date' ) )", GMV, "Sales"),
    ("Item GMV", "SUM ( items[price] )", GMV, "Sales"),
    ("Item GMV Jan-Aug 2017",
     "CALCULATE ( [Item GMV], DATESBETWEEN ( 'Date'[Date], DATE ( 2017, 1, 1 ), DATE ( 2017, 8, 31 ) ) )", GMV, "Sales"),
    ("Item GMV Jan-Aug 2018",
     "CALCULATE ( [Item GMV], DATESBETWEEN ( 'Date'[Date], DATE ( 2018, 1, 1 ), DATE ( 2018, 8, 31 ) ) )", GMV, "Sales"),
    ("GMV Added (BRL)", "[Item GMV Jan-Aug 2018] - [Item GMV Jan-Aug 2017]", GMV, "Sales"),
    ("GMV Growth %", "DIVIDE ( [GMV Added (BRL)], [Item GMV Jan-Aug 2017] )", PCT, "Sales"),
    ("Share of All Growth",
     "DIVIDE ( [GMV Added (BRL)], CALCULATE ( [GMV Added (BRL)], ALL ( items[category] ) ) )", PCT, "Sales"),
    ("Delivered Orders", "CALCULATE ( [Orders], orders[is_delivered] = 1 )", "#,0", "Delivery"),
    ("Late Orders", "CALCULATE ( [Orders], orders[is_late] = 1 )", "#,0", "Delivery"),
    ("% Late", "DIVIDE ( [Late Orders], [Delivered Orders] )", PCT, "Delivery"),
    ("Median Delivery Days", "CALCULATE ( MEDIAN ( orders[delivery_days] ), orders[is_delivered] = 1 )", "0.0", "Delivery"),
    ("Avg Promised Days", "CALCULATE ( AVERAGE ( orders[promised_days] ), orders[is_delivered] = 1 )", "0.0", "Delivery"),
    ("Avg Review", "AVERAGE ( orders[review_score] )", "0.00", "Reviews"),
    ("% Negative Reviews", """DIVIDE (
    CALCULATE ( [Orders], orders[is_negative_review] = 1 ),
    CALCULATE ( [Orders], NOT ISBLANK ( orders[review_score] ) )
)""", PCT, "Reviews"),
    ("RFM Customers", "COUNTROWS ( customer_rfm )", "#,0", "Customers"),
    ("% Repeat Customers",
     "DIVIDE ( COUNTROWS ( FILTER ( customer_rfm, customer_rfm[orders] >= 2 ) ), COUNTROWS ( customer_rfm ) )",
     PCT, "Customers"),
    ("% Back Another Day",
     "DIVIDE ( COUNTROWS ( FILTER ( customer_rfm, INT ( customer_rfm[last_purchase] ) > INT ( customer_rfm[first_purchase] ) ) ), COUNTROWS ( customer_rfm ) )",
     PCT, "Customers"),
    ("Share of Customers",
     "DIVIDE ( COUNTROWS ( customer_rfm ), CALCULATE ( COUNTROWS ( customer_rfm ), ALL ( customer_rfm[segment] ) ) )",
     PCT, "Customers"),
    ("Share of Customer GMV",
     "DIVIDE ( SUM ( customer_rfm[monetary] ), CALCULATE ( SUM ( customer_rfm[monetary] ), ALL ( customer_rfm[segment] ) ) )",
     PCT, "Customers"),
    ("Retention %", """VAR k = MAX ( cohort_retention[month_k] )
RETURN
    IF (
        k >= 1 && k <= 12,
        DIVIDE ( SUM ( cohort_retention[active_customers] ), SUM ( cohort_retention[cohort_customers] ) )
    )""", "0.00%", "Customers"),
    ("Seller Count", "COUNTROWS ( seller_scorecard )", "#,0", "Sellers"),
    ("Share of Seller GMV",
     "DIVIDE ( SUM ( seller_scorecard[gmv] ), CALCULATE ( SUM ( seller_scorecard[gmv] ), ALL ( seller_scorecard ) ) )",
     PCT, "Sellers"),
    ("Share of Late Orders",
     "DIVIDE ( SUM ( seller_scorecard[late_orders] ), CALCULATE ( SUM ( seller_scorecard[late_orders] ), ALL ( seller_scorecard ) ) )",
     PCT, "Sellers"),
    ("Share of Negative Reviews",
     "DIVIDE ( SUM ( seller_scorecard[negative_orders] ), CALCULATE ( SUM ( seller_scorecard[negative_orders] ), ALL ( seller_scorecard ) ) )",
     PCT, "Sellers"),
    ("Item Freight", "SUM ( items[freight_charged] )", GMV, "Freight"),
    ("Item Freight % of GMV", "DIVIDE ( [Item Freight], [Item GMV] )", PCT, "Freight"),
    ("Items Freight Over Price", "CALCULATE ( COUNTROWS ( items ), items[freight_over_price] = 1 )", "#,0", "Freight"),
    ("Negative Reviews", "COUNTROWS ( negative_reviews )", "#,0", "Complaints"),
    ("% Negative Reviews With Text",
     "DIVIDE ( CALCULATE ( COUNTROWS ( negative_reviews ), negative_reviews[has_text] = 1 ), COUNTROWS ( negative_reviews ) )",
     PCT, "Complaints"),
    ("Reviews With Category", "DISTINCTCOUNT ( review_complaints[review_id] )", "#,0", "Complaints"),
]

RELATIONSHIPS = [
    ("orders", "purchase_date", "Date", "Date"),
    ("items", "order_id", "orders", "order_id"),
    ("items", "category", "category_rank", "category"),
    ("orders", "customer_unique_id", "customer_rfm", "customer_unique_id"),
    ("negative_reviews", "order_id", "orders", "order_id"),
    ("review_complaints", "review_id", "negative_reviews", "review_id"),
]


def column_block(table, name, dtype, fmt, hidden, source=True, expression=None, sort_by=None, key=False):
    head = f"\tcolumn {q(name)}" + (" =" if expression else "")
    lines = [head]
    if expression:
        for el in expression.splitlines():
            lines.append("\t\t\t" + el)
    lines.append(f"\t\tdataType: {dtype}")
    if fmt:
        lines.append(f"\t\tformatString: {fmt}")
    if key:
        lines.append("\t\tisKey")
    if hidden:
        lines.append("\t\tisHidden")
    lines.append(f"\t\tlineageTag: {tag(table, name)}")
    lines.append("\t\tsummarizeBy: none")
    if source and not expression:
        lines.append(f"\t\tsourceColumn: {name}")
    if sort_by:
        lines.append(f"\t\tsortByColumn: {q(sort_by)}")
    lines.append("")
    lines.append("\t\tannotation SummarizationSetBy = User")
    lines.append("")
    return lines


def partition_block(table, mlines):
    out = [f"\tpartition {q(table)} = m", "\t\tmode: import", "\t\tsource ="]
    out += ["\t\t\t\t" + l for l in mlines]
    out.append("")
    return out


def write_table(table, header_extra, columns_lines, mlines, measures_lines=()):
    lines = [f"table {q(table)}", f"\tlineageTag: {tag(table)}"] + list(header_extra) + [""]
    lines += list(measures_lines)
    lines += columns_lines
    lines += partition_block(table, mlines)
    lines.append("\tannotation PBI_ResultType = Table")
    lines.append("")
    (SM / "tables" / f"{table}.tmdl").write_text("\n".join(lines), encoding="utf-8")


def build_model():
    tdir = SM / "tables"
    if tdir.exists():
        shutil.rmtree(tdir)
    tdir.mkdir(parents=True)

    for table, (item, cols) in TABLES.items():
        clines = []
        for name, dtype, fmt, hidden in cols:
            clines += column_block(table, name, dtype, fmt, hidden)
        for name, dtype, expr in CALC_COLUMNS.get(table, []):
            clines += column_block(table, name, dtype, None, False, expression=expr)
        mlines = []
        if table == "orders":
            for name, expr, fmt, folder in MEASURES:
                el = expr.splitlines()
                if len(el) == 1:
                    mlines.append(f"\tmeasure {q(name)} = {el[0]}")
                else:
                    mlines.append(f"\tmeasure {q(name)} =")
                    mlines += ["\t\t\t" + l for l in el]
                mlines.append(f"\t\tformatString: {fmt}")
                mlines.append(f"\t\tdisplayFolder: {folder}")
                mlines.append(f"\t\tlineageTag: {tag('measure', name)}")
                mlines.append("")
        write_table(table, [], clines, sql_source(item), mlines)

    # Date table (Power Query, so it loads like any other table)
    date_m = [
        "let",
        "    Start = #date(2017, 1, 1),",
        "    Days = Duration.Days(#date(2018, 8, 31) - Start) + 1,",
        "    Dates = List.Dates(Start, Days, #duration(1, 0, 0, 0)),",
        '    T0 = Table.FromList(Dates, Splitter.SplitByNothing(), {"Date"}),',
        '    T1 = Table.TransformColumnTypes(T0, {{"Date", type date}}),',
        '    T2 = Table.AddColumn(T1, "Year", each Date.Year([Date]), Int64.Type),',
        '    T3 = Table.AddColumn(T2, "MonthStart", each Date.StartOfMonth([Date]), type date),',
        '    T4 = Table.AddColumn(T3, "Month", each Date.ToText([Date], [Format = "MMM yyyy", Culture = "en-US"]), type text),',
        '    T5 = Table.AddColumn(T4, "Weekday", each Date.DayOfWeekName([Date], "en-US"), type text),',
        '    T6 = Table.AddColumn(T5, "WeekdayNo", each Date.DayOfWeek([Date], Day.Monday) + 1, Int64.Type)',
        "in",
        "    T6",
    ]
    dcols = []
    dcols += column_block("Date", "Date", "dateTime", "Short Date", False, key=True)
    dcols += column_block("Date", "Year", "int64", "0", False)
    dcols += column_block("Date", "MonthStart", "dateTime", "mmm yyyy", True)
    dcols += column_block("Date", "Month", "string", None, False, sort_by="MonthStart")
    dcols += column_block("Date", "Weekday", "string", None, False, sort_by="WeekdayNo")
    dcols += column_block("Date", "WeekdayNo", "int64", "0", True)
    write_table("Date", ["\tdataCategory: Time"], dcols, date_m)

    # Category ranking: top 10 categories by item GMV, the rest grouped as "All other categories"
    rank_m = [
        "let",
        f'    Source = Sql.Database("{SERVER}", "{DATABASE}"),',
        '    Items = Source{[Schema="rpt",Item="fact_items"]}[Data],',
        '    Grouped = Table.Group(Items, {"category"}, {{"category_gmv", each List.Sum([price]), type number}}),',
        '    Sorted = Table.Sort(Grouped, {{"category_gmv", Order.Descending}}),',
        '    Ranked = Table.AddIndexColumn(Sorted, "category_rank", 1, 1, Int64.Type),',
        '    Label = Table.AddColumn(Ranked, "Category Top 10", each if [category_rank] <= 10 then [category] else "All other categories", type text),',
        '    LabelOrder = Table.AddColumn(Label, "label_order", each if [category_rank] <= 10 then [category_rank] else 11, Int64.Type)',
        "in",
        "    LabelOrder",
    ]
    rcols = []
    rcols += column_block("category_rank", "category", "string", None, False)
    rcols += column_block("category_rank", "category_gmv", "double", "#,0", True)
    rcols += column_block("category_rank", "category_rank", "int64", "0", False)
    rcols += column_block("category_rank", "Category Top 10", "string", None, False, sort_by="label_order")
    rcols += column_block("category_rank", "label_order", "int64", "0", True)
    write_table("category_rank", [], rcols, rank_m)

    rel = []
    for f_t, f_c, t_t, t_c in RELATIONSHIPS:
        rel += [f"relationship {tag('rel', f_t, f_c, t_t)}",
                f"\tfromColumn: {q(f_t)}.{q(f_c)}",
                f"\ttoColumn: {q(t_t)}.{q(t_c)}", ""]
    (SM / "relationships.tmdl").write_text("\n".join(rel), encoding="utf-8")

    model = (SM / "model.tmdl").read_text(encoding="utf-8")
    model = model.split("\nref table")[0].rstrip() + "\n"
    if "ref cultureInfo" in model:
        head, _, _ = model.partition("ref cultureInfo")
        model = head.rstrip() + "\n\n"
        order = ["orders", "items", "category_rank", "customer_rfm", "seller_scorecard",
                 "cohort_retention", "negative_reviews", "review_complaints", "Date"]
        model += "".join(f"ref table {q(t)}\n" for t in order)
        model += "\nref cultureInfo en-US\n"
    (SM / "model.tmdl").write_text(model, encoding="utf-8")


# ---------------------------------------------------------------- report
VC_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.4.0/schema.json"
PAGE_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/2.2.0/schema.json"
M = "orders"  # table that holds the measures


def lit(v):
    return {"expr": {"Literal": {"Value": v}}}


def measure(name):
    return {"Measure": {"Expression": {"SourceRef": {"Entity": M}}, "Property": name}}, f"{M}.{name}", name


def column(table, name):
    return {"Column": {"Expression": {"SourceRef": {"Entity": table}}, "Property": name}}, f"{table}.{name}", name


def projections(fields):
    return {"projections": [{"field": f, "queryRef": r, "nativeQueryRef": n} for f, r, n in fields]}


def title_obj(text, size=12):
    return {"title": [{"properties": {
        "show": lit("true"), "text": lit("'" + text.replace("'", "''") + "'"),
        "fontSize": lit(f"{size}D")}}],
        "subTitle": [{"properties": {"show": lit("false")}}]}


LABELS = {"labels": [{"properties": {"show": lit("true")}}]}
NO_HEADER = {"header": [{"properties": {"show": lit("false")}}]}
# card display units: (units, decimals)
CARD_UNITS = {"Product GMV": (1000000, 2), "Orders": (1000, 1), "Customers": (1000, 1),
              "RFM Customers": (1000, 1), "Negative Reviews": (1000, 1)}


def heatmap(mname):
    """Background colour scale (white -> blue) on a matrix measure."""
    f, ref, _ = measure(mname)
    color = lambda c: {"Literal": {"Value": f"'{c}'"}}
    return {"values": [{
        "properties": {"backColor": {"solid": {"color": {"expr": {"FillRule": {
            "Input": f,
            "FillRule": {"linearGradient2": {
                "min": {"color": color("#FFFFFF")}, "max": {"color": color("#118DFF")},
                "nullColoringStrategy": {"strategy": {"Literal": {"Value": "'noColor'"}}}}}}}}}}},
        "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}], "metadata": ref}}]}


class Page:
    def __init__(self, pid, name, title, subtitle):
        self.pid, self.name, self.visuals = pid, name, []
        self.text(f"{pid}_title", 20, 6, 850, 84, [(title, 15, True, "#252423"), (subtitle, 9, False, "#605E5C")])

    def add(self, vid, vtype, x, y, w, h, roles=None, title=None, sort=None, objects=None):
        v = {"visualType": vtype}
        if roles:
            v["query"] = {"queryState": {role: projections(f) for role, f in roles.items()}}
            if sort:
                f, _, _ = sort[0]
                v["query"]["sortDefinition"] = {"sort": [{"field": f, "direction": sort[1]}], "isDefaultSort": True}
        if objects:
            v["objects"] = objects
        if title:
            v["visualContainerObjects"] = title_obj(title)
        v["drillFilterOtherVisuals"] = True
        self.visuals.append({
            "$schema": VC_SCHEMA, "name": vid,
            "position": {"x": x, "y": y, "z": len(self.visuals) * 1000, "height": h, "width": w,
                         "tabOrder": len(self.visuals) * 1000},
            "visual": v})

    def text(self, vid, x, y, w, h, runs):
        paragraphs = []
        for text, size, bold, color in runs:
            style = {"fontSize": f"{size}pt", "color": color}
            if bold:
                style["fontWeight"] = "bold"
            paragraphs.append({"textRuns": [{"value": text, "textStyle": style}]})
        self.add(vid, "textbox", x, y, w, h, objects={"general": [{"properties": {"paragraphs": paragraphs}}]})

    def card(self, vid, x, y, mname, w=200, h=100, label_size=None):
        objects = {}
        if mname in CARD_UNITS:
            units, decimals = CARD_UNITS[mname]
            objects["labels"] = [{"properties": {"labelDisplayUnits": lit(f"{units}D"),
                                                 "labelPrecision": lit(f"{decimals}L")}}]
        if label_size:
            objects["categoryLabels"] = [{"properties": {"fontSize": lit(f"{label_size}D")}}]
        objects = objects or None
        self.add(vid, "card", x, y, w, h, roles={"Values": [measure(mname)]}, objects=objects)

    def slicers(self):
        self.add(f"{self.pid}_sl_date", "slicer", 880, 6, 250, 84,
                 roles={"Values": [column("Date", "Date")]}, title="Purchase date", objects=NO_HEADER)
        self.add(f"{self.pid}_sl_state", "slicer", 1140, 6, 120, 84,
                 roles={"Values": [column("orders", "customer_state")]}, title="Customer state",
                 objects={"data": [{"properties": {"mode": lit("'Dropdown'")}}], **NO_HEADER})

    def write(self, pdir):
        d = pdir / self.pid
        (d / "visuals").mkdir(parents=True)
        (d / "page.json").write_text(json.dumps({
            "$schema": PAGE_SCHEMA, "name": self.pid, "displayName": self.name,
            "displayOption": "FitToPage", "height": 720, "width": 1280}, indent=2), encoding="utf-8")
        for v in self.visuals:
            vd = d / "visuals" / v["name"]
            vd.mkdir()
            (vd / "visual.json").write_text(json.dumps(v, indent=2), encoding="utf-8")


def build_report():
    pages = []

    # 1. Executive overview
    p = Page("p1_overview", "1. Overview",
             "R$ 13.45M product sales in 20 months: growth came from more orders, not bigger baskets",
             "Jan 2017 - Aug 2018, orders not canceled. Sales = product price (GMV); freight is shown apart; no cost data, so no profit.")
    p.slicers()
    for i, m in enumerate(["Product GMV", "Orders", "Avg Order GMV", "Customers", "% Late", "Avg Review"]):
        p.card(f"p1_card{i}", 20 + i * 207, 92, m)
    p.add("p1_trend", "lineChart", 20, 205, 610, 250,
          roles={"Category": [column("Date", "Month")], "Y": [measure("Product GMV"), measure("GMV LY")]},
          title="Monthly product GMV vs same month last year",
          sort=(column("Date", "Month"), "Ascending"))
    p.add("p1_cat", "clusteredBarChart", 650, 205, 610, 505,
          roles={"Category": [column("category_rank", "Category Top 10")], "Y": [measure("Item GMV")]},
          title="Top 10 categories hold 62% of GMV; the other 64 share the rest",
          sort=(column("category_rank", "Category Top 10"), "Ascending"), objects=LABELS)
    p.add("p1_state", "clusteredBarChart", 20, 465, 290, 245,
          roles={"Category": [column("orders", "customer_state")], "Y": [measure("Product GMV")]},
          title="GMV by customer state", sort=(measure("Product GMV"), "Descending"))
    p.text("p1_insights", 320, 465, 310, 245, [
        ("Key findings", 12, True, "#252423"),
        ("1. Sales +138% (Jan-Aug 2018 vs 2017); average order flat (+0.4%).", 9, False, "#252423"),
        ("2. Late + undelivered = 8% of orders but 39% of negative reviews.", 9, False, "#252423"),
        ("3. 96% of the extra orders were first orders; 97% of customers bought once, and retention is not improving.", 9, False, "#252423"),
        ("4. Freight charged = 16.6% of GMV; a third of what customers pay on orders under R$ 50.", 9, False, "#252423"),
    ])
    pages.append(p)

    # 2. Sales patterns
    p = Page("p2_sales", "2. Sales patterns",
             "Weekdays sell more than weekends; health_beauty and watches_gifts added the most money",
             "GMV per calendar day counts every day in range (zero-order days included). Order hours are order times, not conversion: there is no visit data.")
    p.slicers()
    p.add("p2_weekday", "clusteredColumnChart", 20, 92, 610, 300,
          roles={"Category": [column("Date", "Weekday")], "Y": [measure("GMV per Calendar Day")]},
          title="Average GMV per calendar day, by weekday", sort=(column("Date", "Weekday"), "Ascending"),
          objects=LABELS)
    p.add("p2_hour", "clusteredColumnChart", 650, 92, 610, 300,
          roles={"Category": [column("orders", "purchase_hour")], "Y": [measure("Orders")]},
          title="Orders by hour of purchase (order times, not conversion)",
          sort=(column("orders", "purchase_hour"), "Ascending"))
    p.add("p2_growth", "tableEx", 20, 402, 1240, 308,
          roles={"Values": [column("items", "category"), measure("Item GMV Jan-Aug 2017"),
                            measure("Item GMV Jan-Aug 2018"), measure("GMV Added (BRL)"),
                            measure("GMV Growth %"), measure("Share of All Growth")]},
          title="Category growth, Jan-Aug 2018 vs Jan-Aug 2017 (equal periods), sorted by BRL added",
          sort=(measure("GMV Added (BRL)"), "Descending"))
    pages.append(p)

    # 3. Delivery
    p = Page("p3_delivery", "3. Delivery",
             "Late and undelivered orders are 8% of orders but 39% of bad reviews",
             "Median delivery 10 days vs 24 promised. Late = delivered after the estimated date. 72% of late orders were handed over by the seller on time.")
    p.slicers()
    for i, m in enumerate(["Median Delivery Days", "Avg Promised Days", "% Late", "% Negative Reviews"]):
        p.card(f"p3_card{i}", 20 + i * 310, 92, m, w=300)
    p.add("p3_bucket", "clusteredColumnChart", 20, 205, 610, 250,
          roles={"Category": [column("orders", "Delay Bucket")], "Y": [measure("% Negative Reviews")]},
          title="% negative reviews by delivery timing: 32% at 1-3 days late, vs 9% on time",
          sort=(column("orders", "Delay Bucket"), "Ascending"), objects=LABELS)
    p.add("p3_month", "lineChart", 650, 205, 610, 250,
          roles={"Category": [column("Date", "Month")], "Y": [measure("% Late")]},
          title="% late by month: spikes in Nov 2017 and Feb-Mar 2018",
          sort=(column("Date", "Month"), "Ascending"))
    p.add("p3_state", "clusteredColumnChart", 20, 465, 1240, 245,
          roles={"Category": [column("orders", "customer_state")], "Y": [measure("% Late")]},
          title="% late by customer state: six North-East states and RJ are above 12% (RR has only 40 orders)",
          sort=(measure("% Late"), "Descending"), objects=LABELS)
    pages.append(p)

    # 4. Sellers
    p = Page("p4_sellers", "4. Sellers",
             "74 problem sellers: 7% of GMV but 15% of negative reviews",
             "Tiers from the Phase 4 scorecard (sellers with 30+ orders are rated). A 2-seller order counts once per seller: own GMV, shared lateness and review.")
    p.add("p4_sl_tier", "slicer", 1060, 8, 200, 74,
          roles={"Values": [column("seller_scorecard", "tier")]}, title="Seller tier",
          objects={"data": [{"properties": {"mode": lit("'Dropdown'")}}], **NO_HEADER})
    p.card("p4_card0", 20, 92, "Seller Count")
    p.add("p4_tier", "clusteredBarChart", 230, 92, 1030, 250,
          roles={"Category": [column("seller_scorecard", "tier")],
                 "Y": [measure("Share of Seller GMV"), measure("Share of Late Orders"), measure("Share of Negative Reviews")]},
          title="Share of GMV vs share of late orders and negative reviews, by seller tier",
          sort=(column("seller_scorecard", "tier"), "Ascending"))
    p.add("p4_table", "tableEx", 20, 352, 1240, 358,
          roles={"Values": [column("seller_scorecard", c) for c in
                            ["seller_id", "seller_state", "tier", "orders", "gmv", "pct_late",
                             "pct_missed_deadline", "avg_review", "pct_negative"]]},
          title="Seller scorecard (largest sellers first)", sort=(column("seller_scorecard", "gmv"), "Descending"))
    pages.append(p)

    # 5. Customers
    p = Page("p5_customers", "5. Customers",
             "97% of customers buy once, and retention is not improving",
             "Repeat = 2+ orders (same-day orders included). Back another day and Retention count only orders on a later day than the first. Customer = customer_unique_id.")
    p.card("p5_card0", 20, 92, "% Repeat Customers", w=142, label_size=8)
    p.card("p5_card1", 168, 92, "% Back Another Day", w=142, label_size=8)
    p.add("p5_seg", "clusteredColumnChart", 330, 92, 930, 250,
          roles={"Category": [column("customer_rfm", "segment")],
                 "Y": [measure("Share of Customers"), measure("Share of Customer GMV")]},
          title="RFM segments: share of customers vs share of GMV (lost big spenders = 29% of GMV)",
          sort=(column("customer_rfm", "segment"), "Ascending"), objects=LABELS)
    p.text("p5_note", 20, 200, 290, 142, [
        ("Growth depends on new customers: 96% of the extra orders in 2018 were first orders.", 9, False, "#252423"),
        ("To test: a 2nd-order offer in the first 30-60 days, and a win-back campaign for 14k lost big spenders.", 9, False, "#252423"),
    ])
    p.add("p5_cohort", "pivotTable", 20, 352, 1240, 358,
          roles={"Rows": [column("cohort_retention", "cohort_month")],
                 "Columns": [column("cohort_retention", "month_k")],
                 "Values": [measure("Retention %")]},
          title="Cohort retention: % of each first-purchase month active k months later (months 1-12; blank = not yet in data)",
          objects={**heatmap("Retention %"),
                   # the right-hand "Total" column mixes cohorts of different ages, so hide it
                   "subTotals": [{"properties": {"columnSubtotals": lit("false")}}]})
    pages.append(p)

    # 6. Complaints and freight
    p = Page("p6_complaints", "6. Complaints & freight",
             "Non-delivery and missing items lead complaints; freight charged = 16.6% of GMV",
             "Reviews: all negative reviews 2016-2018, incl. canceled orders (keyword rules; a review can have several). Freight = charged to customers, not cost.")
    p.slicers()
    for i, m in enumerate(["Negative Reviews", "% Negative Reviews With Text", "Items Freight Over Price",
                           "Freight % of GMV"]):
        p.card(f"p6_card{i}", 20 + i * 310, 92, m, w=300)
    p.add("p6_compl", "clusteredBarChart", 20, 205, 610, 505,
          roles={"Category": [column("review_complaints", "category")], "Y": [measure("Reviews With Category")]},
          title="Negative reviews by complaint category (multi-label)",
          sort=(measure("Reviews With Category"), "Descending"),
          objects={"labels": [{"properties": {"show": lit("true"), "labelDisplayUnits": lit("1D")}}]})
    p.add("p6_freight", "clusteredColumnChart", 650, 205, 610, 505,
          roles={"Category": [column("category_rank", "Category Top 10")], "Y": [measure("Item Freight % of GMV")]},
          title="Freight charged as % of product GMV, top 10 categories",
          sort=(column("category_rank", "Category Top 10"), "Ascending"), objects=LABELS)
    pages.append(p)

    pdir = RP / "pages"
    shutil.rmtree(pdir)
    pdir.mkdir()
    for pg in pages:
        pg.write(pdir)
    (pdir / "pages.json").write_text(json.dumps({
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/pagesMetadata/1.1.0/schema.json",
        "pageOrder": [pg.pid for pg in pages], "activePageName": pages[0].pid}, indent=2), encoding="utf-8")


if __name__ == "__main__":
    build_model()
    build_report()
    print("built", ROOT)
