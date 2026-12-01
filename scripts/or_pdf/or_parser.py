"""Offline OR PDF parser: pypdf layout-mode extraction, per-variant row parsing,
constraint-based splitting of joined numeric tokens, and arithmetic validation.

Three bounded layout variants (detected per document, never assumed from era):
  comp_old  - "SJ..." report id; 2 rounds; overall total printed before speed on the
              round-1 line (joined with speed); 2-digit gate; zero-gap joins.
  comp_new  - "WC_YYYY_..." report id; 2 rounds; overall total rightmost; clean tokens.
  qual      - "Results Qualification"; single round; one rightmost TOTAL (= round pts).

Every published value must pass arithmetic checks within explicit tolerances; rows that
fail or are ambiguous are quarantined with their raw text, never silently dropped or
guessed. Identity resolution is deliberately NOT done here (R owns bib->FIS code).
"""
from __future__ import annotations
import re
from dataclasses import dataclass, field

# Explicit rounding tolerances (FIS points are published to 0.1).
TOL_POINTS = 0.10        # component sums / round total / overall total
TOL_STYLE = 0.0          # style is an exact sum of three 0.5-step marks
SPEED_RANGE = (55.0, 120.0)
DIST_RANGE = (50.0, 260.0)

JUMPER_START = re.compile(r"^\s*(\d+)\.\s+(\d+)\s")
NQ_HEADER = re.compile(r"not qualified for (?:2nd|final) round", re.I)
STATUS_TOKEN = re.compile(r"\b(DSQ|DNS|DNF)\b")


def extract_pages(path):
    from pypdf import PdfReader
    r = PdfReader(path)
    return [(pg.extract_text(extraction_mode="layout") or "") for pg in r.pages]


# --------------------------------------------------------------------------- header
def _num(pattern, text, group=1, cast=float, flags=0):
    m = re.search(pattern, text, flags)
    if not m:
        return None
    try:
        return cast(m.group(group))
    except (ValueError, IndexError):
        return None


def parse_header(page0):
    h = {}
    h["report_id"] = None
    h["report_version"] = None
    h["report_created"] = None
    m = re.search(r"(\S+_73[A-Z]\d)\s+(v?\d+\.\d+)\s+report created\s+(.+?)\s+Page", page0)
    if not m:
        m = re.search(r"(\S+_73[A-Z]\d)\s+(v?\d+\.\d+)\s+report created\s+(.+)", page0)
    if m:
        h["report_id"] = m.group(1)
        h["report_version"] = m.group(2)
        h["report_created"] = m.group(3).strip()
    # session type from the title block
    h["session_type"] = "qualification" if re.search(r"Results Qualification", page0) else "competition"
    # hill data (flexible whitespace: layout mode spreads columns)
    h["hill_k"] = _num(r"K-POINT\s+(\d+(?:\.\d+)?)\s*m", page0, flags=re.I)
    h["meter_value"] = _num(r"METER VALUE\s+(\d+(?:\.\d+)?)", page0, flags=re.I)
    h["gate_factor"] = _num(r"GATE FACTOR\s+(\d+(?:\.\d+)?)", page0, flags=re.I)
    wm = re.search(r"WIND FACTORS[^0-9]*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)", page0, re.I)
    h["wind_head"] = float(wm.group(1)) if wm else None
    h["wind_tail"] = float(wm.group(2)) if wm else None
    hm = re.search(r"HILL SIZE HS[^0-9]*(\d+(?:\.\d+)?)\s*m", page0, re.I)
    h["hill_hs"] = float(hm.group(1)) if hm else None
    # judges A-E: single letter, name, (NAT). Jury roles are not single A-E letters and
    # officials carry (FIS), so this isolates the five judges.
    judges = {}
    for jm in re.finditer(r"(?:^|\s)([A-E])\s+([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+)+)\s+\(([A-Z]{3})\)", page0):
        letter = jm.group(1)
        if letter not in judges:
            judges[letter] = {"name": jm.group(2).strip(), "nation": jm.group(3)}
    h["judges"] = judges
    # start / finish time and date (best effort; kept as raw strings)
    h["start_time"] = _num(r"Start Time:\s*([0-9:]+)", page0, cast=str)
    h["finish_time"] = _num(r"Finish Time:\s*([0-9:]+)", page0, cast=str)
    return h


def detect_variant(header):
    rid = header.get("report_id") or ""
    if header.get("session_type") == "qualification":
        return "qual"
    if rid.startswith("WC_"):
        return "comp_new"
    if re.match(r"^SJ[MW]", rid):
        return "comp_old"
    return "unsupported"


# --------------------------------------------------------------------------- numeric cursor
class Cursor:
    """Walks whitespace tokens; can consume a leading number out of a joined token."""

    def __init__(self, tokens):
        self.tokens = list(tokens)
        self.i = 0
        self.off = 0

    def done(self):
        return self.i >= len(self.tokens)

    def rest(self):
        if self.done():
            return ""
        return self.tokens[self.i][self.off:]

    def peek_token(self):
        return self.tokens[self.i] if not self.done() else ""

    def _advance(self, n):
        self.off += n
        if not self.done() and self.off >= len(self.tokens[self.i]):
            self.i += 1
            self.off = 0

    def consume_token(self):
        t = self.rest()
        self.i += 1
        self.off = 0
        return t

    def number(self):
        m = re.match(r"^-?\d+(?:\.\d+)?", self.rest())
        if not m:
            raise ValueError(f"expected number at {self.rest()!r}")
        self._advance(len(m.group(0)))
        return float(m.group(0))

    def anchored(self, expected, tol, decimals=1):
        """Consume the leading fixed-decimal number that must equal `expected`."""
        pat = r"^-?\d+\.\d" if decimals == 1 else r"^-?\d+(?:\.\d+)?"
        m = re.match(pat, self.rest())
        if not m:
            raise ValueError(f"expected anchored number at {self.rest()!r}")
        val = float(m.group(0))
        if expected is None or abs(val - expected) > tol + 1e-9:
            raise ValueError(f"anchored value {val} != expected {expected} at {self.rest()!r}")
        self._advance(len(m.group(0)))
        return val


def _middle3_sum(marks):
    s = sorted(marks)
    return sum(s[1:4])  # drop one min and one max


def _wind_points(wind, head, tail):
    if wind is None or head is None or tail is None:
        return None
    factor = head if wind > 0 else tail
    return -wind * factor


def _split_total_speed(tok):
    m = re.match(r"^(\d+\.\d)(\d+\.\d)$", tok)
    if not m:
        raise ValueError(f"cannot split total+speed {tok!r}")
    total, speed = float(m.group(1)), float(m.group(2))
    if not (SPEED_RANGE[0] <= speed <= SPEED_RANGE[1]):
        raise ValueError(f"speed {speed} out of range in {tok!r}")
    return total, speed


# --------------------------------------------------------------------------- round parsing
def parse_round(cur, variant, hill, *, total_prefix=False, total_suffix=False,
                has_round_rank=True, is_qual=False):
    """Extract one round's numeric fields from the cursor. Returns (fields, raw_consumed)."""
    f = {}
    start_i, start_off = cur.i, cur.off
    total = None
    if total_prefix:
        total, speed = _split_total_speed(cur.peek_token())
        cur.consume_token()
        f["speed_kmh"] = speed
    else:
        f["speed_kmh"] = cur.number()
    f["distance_m"] = cur.number()
    f["distance_points"] = cur.number()
    marks = [cur.number() for _ in range(5)]
    f["judges"] = marks
    style_expected = _middle3_sum(marks)
    f["style_points"] = cur.anchored(style_expected, TOL_STYLE)
    # gate: remainder of the current token (may carry a gate-change annotation)
    gate_raw = cur.consume_token()
    gm = re.match(r"^(\d+)", gate_raw)
    f["gate_raw"] = gate_raw
    f["gate"] = int(gm.group(1)) if gm else None
    gcm = re.search(r"(\d+)\s*(?:→|->)\s*©?\s*(\d+)", gate_raw)
    f["gate_change"] = f"{gcm.group(1)}->{gcm.group(2)}" if gcm else None
    # gate points present iff the next token is a 1-decimal number (wind is 2-decimal)
    nxt = cur.peek_token()
    if re.match(r"^-?\d+\.\d$", nxt):
        f["gate_points"] = cur.number()
    elif re.match(r"^-?\d+\.\d\d$", nxt):
        f["gate_points"] = 0.0
    else:
        raise ValueError(f"cannot classify token after gate: {nxt!r}")
    f["wind_ms"] = cur.number()
    wp_expected = _wind_points(f["wind_ms"], hill.get("wind_head"), hill.get("wind_tail"))
    f["wind_points"] = cur.anchored(wp_expected, TOL_POINTS)
    f["round_points"] = cur.number()
    if has_round_rank:
        rr = cur.consume_token()
        rm = re.match(r"^=?(\d+)\.", rr)
        f["round_rank"] = int(rm.group(1)) if rm else None
    else:
        f["round_rank"] = None
    if total_suffix:
        total = cur.number()
    f["overall_points"] = total
    # validation -------------------------------------------------------------
    errs = []
    dv = None
    if hill.get("hill_k") is not None and hill.get("meter_value") is not None:
        # Flying hills (K >= 185) award 120 points at K; normal/large award 60.
        base = 120.0 if hill["hill_k"] >= 185 else 60.0
        dv = base + (f["distance_m"] - hill["hill_k"]) * hill["meter_value"]
        if abs(f["distance_points"] - dv) > TOL_POINTS + 1e-9:
            errs.append(f"distance_points {f['distance_points']} != computed {dv:.2f}")
    comp_sum = f["distance_points"] + f["style_points"] + f["gate_points"] + f["wind_points"]
    if abs(f["round_points"] - comp_sum) > TOL_POINTS + 1e-9:
        errs.append(f"round_points {f['round_points']} != component sum {comp_sum:.2f}")
    f["_errors"] = errs
    f["_raw"] = " ".join(cur.tokens[start_i:cur.i + 1])
    return f


# --------------------------------------------------------------------------- identity
def parse_identity(tokens):
    """tokens = full whitespace tokens of the jumper's first line."""
    rank = int(tokens[0].rstrip("."))
    bib = int(tokens[1])
    # numeric tail begins at the first token with a decimal point (speed / total+speed).
    # Club names may contain integers ("SC 1906", "07"), so a bare integer is not a cue.
    num_start = None
    for k in range(2, len(tokens)):
        if re.match(r"^-?\d+\.\d", tokens[k]):
            num_start = k
            break
    if num_start is None or num_start < 3:
        raise ValueError(f"no numeric tail / nation in {tokens!r}")
    nation_tok = tokens[num_start - 1]
    # nation is a 3-letter code; a DOB year may be fused in front of it ("1993GER")
    nm = re.search(r"([A-Z]{3})$", nation_tok)
    nation = nm.group(1) if nm else nation_tok
    name_toks = tokens[2:num_start - 1]
    # strip an inline DOB day+month trailing the name ("... Karl 11 FEB")
    if len(name_toks) >= 2 and re.match(r"^\d{1,2}$", name_toks[-2]) and re.match(r"^[A-Z]{3}$", name_toks[-1]):
        name_toks = name_toks[:-2]
    name_club = " ".join(name_toks)
    return {"rank": rank, "bib": bib, "nation": nation,
            "name_club_raw": name_club, "numeric_tokens": tokens[num_start:]}


DOB_RE = re.compile(r"(\d{1,2}\s+[A-Z]{3}\s+\d{4})")


def parse_dob(line):
    m = DOB_RE.search(line)
    return m.group(1) if m else None


# --------------------------------------------------------------------------- document
@dataclass
class DocResult:
    document: dict = field(default_factory=dict)
    jumps: list = field(default_factory=list)
    judges: list = field(default_factory=list)
    diagnostics: list = field(default_factory=list)


def parse_document(path, meta):
    return parse_document_text(extract_pages(path), meta)


def parse_document_text(pages, meta):
    res = DocResult()
    if not pages:
        res.diagnostics.append({"race_id": meta["race_id"], "issue": "unsupported",
                                "detail": "no pages extracted"})
        return res
    header = parse_header(pages[0])
    variant = detect_variant(header)
    doc = dict(meta)
    doc.update({k: header.get(k) for k in ("report_id", "report_version", "report_created",
                                           "hill_hs", "hill_k", "meter_value", "gate_factor",
                                           "wind_head", "wind_tail", "start_time", "finish_time")})
    doc["layout_variant"] = variant
    doc["n_pages"] = len(pages)
    doc["judges_header"] = header.get("judges", {})
    res.document = doc
    if variant == "unsupported":
        res.diagnostics.append({"race_id": meta["race_id"], "issue": "unsupported",
                                "detail": f"unrecognised report id {header.get('report_id')!r}"})
        return res
    hill = header
    nq = False
    pending = None  # a jumper awaiting its continuation line
    for page in pages:
        for line in page.splitlines():
            if NQ_HEADER.search(line):
                nq = True
                continue
            m = JUMPER_START.match(line)
            if m:
                if pending is not None:
                    _finish_jumper(res, pending, variant, hill, meta)
                tokens = line.split()
                try:
                    ident = parse_identity(tokens)
                except ValueError as e:
                    res.diagnostics.append({"race_id": meta["race_id"], "issue": "parse_error",
                                            "detail": str(e), "raw": line})
                    pending = None
                    continue
                pending = {"ident": ident, "line1": line, "line2": None, "nq": nq,
                           "status": None, "status_reason": None}
                sm = STATUS_TOKEN.search(line)
                if sm:
                    pending["status"] = sm.group(1)
                    tail = line[sm.end():].strip()
                    pending["status_reason"] = tail or None
                continue
            # continuation line (DOB / club + round 2) for the pending jumper
            if pending is not None and line.strip() and not JUMPER_START.match(line):
                if pending["line2"] is None and _is_continuation(line, pending, variant):
                    pending["line2"] = line
                    if pending["status"] is None:
                        sm = STATUS_TOKEN.search(line)
                        if sm:
                            pending["status"] = sm.group(1)
                            pending["status_reason"] = line[sm.end():].strip() or None
                    _finish_jumper(res, pending, variant, hill, meta)
                    pending = None
    if pending is not None:
        _finish_jumper(res, pending, variant, hill, meta)
    return res


def _is_continuation(line, pending, variant):
    # A continuation is indented and is not a section header / jury / hill line.
    if not line.startswith(" "):
        return False
    if re.search(r"(RANK|JUDGES|HILL|K-POINT| Jury|not qualified|Page \d)", line):
        return False
    return True


def _numeric_tail_of(line):
    # The continuation line leads with club and/or DOB (integers + month word); the
    # round-2 numeric tail begins at the first decimal token (speed).
    toks = line.split()
    # A club can overprint DOB and the first numeric fields. Anchor on a
    # complete printed DOB before splitting fixed-one-decimal speed/distance/
    # distance-points/five-marks. Never infer digits from HTML target values.
    dob = re.search(r"\b\d{1,2}\s+[A-Z]{3}\s+\d{4}", line)
    numeric = line[dob.end():].strip() if dob else line
    toks = numeric.split()
    for k, t in enumerate(toks):
        if re.match(r"^-?\d+\.\d", t):
            tail = toks[k:]
            if dob and len(re.findall(r"\.", tail[0])) > 1:
                rest = " ".join(tail)
                split = []
                # speed, distance, distance points and exactly five judge marks
                for _ in range(8):
                    m = re.match(r"\s*(-?\d+\.\d)", rest)
                    if not m:
                        return tail  # ordinary parser will quarantine the row
                    split.append(m.group(1))
                    rest = rest[m.end():]
                return split + rest.split()
            return tail
    return []


def _finish_jumper(res, pending, variant, hill, meta):
    ident = pending["ident"]
    line1, line2 = pending["line1"], pending["line2"]
    nq = pending["nq"]
    is_qual = variant == "qual"
    single = is_qual or nq
    base = {"race_id": meta["race_id"], "document_id": meta["document_id"],
            "bib": ident["bib"], "rank": ident["rank"], "nation": ident["nation"],
            "name_club_raw": ident["name_club_raw"],
            "status": pending["status"] or "OK", "status_reason": pending["status_reason"],
            "section": "not_qualified" if nq else ("qualification" if is_qual else "final")}
    dob = parse_dob(line1) or (parse_dob(line2) if line2 else None)
    base["dob"] = dob
    # round 1 numeric tokens are on line 1
    try:
        cur1 = Cursor(ident["numeric_tokens"])
        if variant == "comp_old":
            f1 = parse_round(cur1, variant, hill, total_prefix=not is_qual,
                             has_round_rank=not is_qual, is_qual=is_qual)
        elif variant == "comp_new":
            f1 = parse_round(cur1, variant, hill, total_suffix=not single,
                             has_round_rank=True, is_qual=False)
        else:  # qual
            f1 = parse_round(cur1, variant, hill, total_prefix=False, total_suffix=False,
                             has_round_rank=False, is_qual=True)
    except ValueError as e:
        res.diagnostics.append({**base, "issue": "failed_parse", "detail": str(e), "raw": line1})
        return
    rounds = [(1, f1)]
    # round 2 (competition finalists only) lives on the continuation line
    if not single and line2:
        tail2 = _numeric_tail_of(line2)
        if tail2:
            try:
                cur2 = Cursor(tail2)
                f2 = parse_round(cur2, variant, hill, total_prefix=False, total_suffix=False,
                                 has_round_rank=True, is_qual=False)
                rounds.append((2, f2))
            except ValueError as e:
                res.diagnostics.append({**base, "issue": "failed_parse_round2",
                                        "detail": str(e), "raw": line2})
    # overall total consistency for competitions
    overall = f1.get("overall_points")
    if not single and len(rounds) == 2:
        s = rounds[0][1]["round_points"] + rounds[1][1]["round_points"]
        if overall is not None and abs(overall - s) > TOL_POINTS + 1e-9:
            f1["_errors"].append(f"overall {overall} != round sum {s:.2f}")
    if single and overall is not None:
        if abs(overall - f1["round_points"]) > TOL_POINTS + 1e-9:
            f1["_errors"].append(f"single-round overall {overall} != round {f1['round_points']}")
    # emit jump + judge rows
    for rnd, f in rounds:
        ok = not f["_errors"]
        jump = {**base, "round": rnd,
                "speed_kmh": f["speed_kmh"], "distance_m": f["distance_m"],
                "distance_points": f["distance_points"], "style_points": f["style_points"],
                "gate": f["gate"], "gate_raw": f["gate_raw"], "gate_change": f["gate_change"],
                "gate_points": f["gate_points"], "wind_ms": f["wind_ms"],
                "wind_points": f["wind_points"], "round_points": f["round_points"],
                "round_rank": f["round_rank"],
                "overall_points": f.get("overall_points") if rnd == 1 else None,
                "arithmetic_ok": ok, "raw_numeric": f["_raw"]}
        res.jumps.append(jump)
        if not ok:
            res.diagnostics.append({**base, "round": rnd, "issue": "failed_arithmetic",
                                    "detail": "; ".join(f["_errors"]), "raw": f["_raw"]})
        for pos, mark in zip("ABCDE", f["judges"]):
            jh = hill.get("judges", {}).get(pos, {})
            res.judges.append({**base, "round": rnd, "position": pos,
                               "judge_name": jh.get("name"), "judge_nation": jh.get("nation"),
                               "raw_mark": mark,
                               "counted": pos not in _dropped_positions(f["judges"])})


def _dropped_positions(marks):
    # one min and one max removed (two distinct positions, even when marks tie)
    idx_min = marks.index(min(marks))
    idx_max = len(marks) - 1 - marks[::-1].index(max(marks))
    if idx_max == idx_min:
        idx_max = (idx_min + 1) % len(marks)
    return {"ABCDE"[idx_min], "ABCDE"[idx_max]}