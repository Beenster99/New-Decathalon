"""Makes athletes/flags/ and athletes/nations.json: every nation a player can run for, with its real flag and national colours.

The flags are the public-domain drawings of https://github.com/hampusborgos/country-flags, only made smaller, each in its own true
proportions. Usage: pip install resvg-py pillow; python flags.py <folder of country-flags>
Codes are the three letters used at athletics meetings. Listed are the nations with an Olympic committee and the four of the United Kingdom.
Northern Ireland has the Union Flag, its only official one.
"""
import collections, io, json, os, sys
import resvg_py
from PIL import Image

CODES = """AF AFG,AL ALB,DZ ALG,AD AND,AO ANG,AG ANT,AR ARG,AM ARM,AW ARU,AS ASA,AU AUS,AT AUT,AZ AZE,BS BAH,BD BAN,BB BAR,BI BDI,BE BEL,BJ BEN,
BM BER,BT BHU,BA BIH,BZ BIZ,BY BLR,BO BOL,BW BOT,BR BRA,BH BRN,BN BRU,BG BUL,BF BUR,CF CAF,KH CAM,CA CAN,KY CAY,CG CGO,TD CHA,CL CHI,CN CHN,
CI CIV,CM CMR,CD COD,CK COK,CO COL,KM COM,CV CPV,CR CRC,HR CRO,CU CUB,CY CYP,CZ CZE,DK DEN,DJ DJI,DM DMA,DO DOM,EC ECU,EG EGY,ER ERI,SV ESA,
ES ESP,EE EST,ET ETH,FJ FIJ,FI FIN,FR FRA,FM FSM,GA GAB,GM GAM,GB GBR,GW GBS,GE GEO,GQ GEQ,DE GER,GH GHA,GR GRE,GD GRN,GT GUA,GN GUI,GU GUM,
GY GUY,HT HAI,HK HKG,HN HON,HU HUN,ID INA,IN IND,IR IRI,IE IRL,IQ IRQ,IS ISL,IL ISR,VI ISV,IT ITA,VG IVB,JM JAM,JO JOR,JP JPN,KZ KAZ,KE KEN,
KG KGZ,KI KIR,KR KOR,XK KOS,SA KSA,KW KUW,LA LAO,LV LAT,LY LBA,LB LBN,LR LBR,LC LCA,LS LES,LI LIE,LT LTU,LU LUX,MG MAD,MA MAR,MY MAS,MW MAW,
MD MDA,MV MDV,MX MEX,MN MGL,MH MHL,MK MKD,ML MLI,MT MLT,ME MNE,MC MON,MZ MOZ,MU MRI,MR MTN,MM MYA,NA NAM,NI NCA,NL NED,NP NEP,NG NGR,NE NIG,
NO NOR,NR NRU,NZ NZL,OM OMA,PK PAK,PA PAN,PY PAR,PE PER,PH PHI,PS PLE,PW PLW,PG PNG,PL POL,PT POR,KP PRK,PR PUR,QA QAT,RO ROU,ZA RSA,RU RUS,
RW RWA,WS SAM,SN SEN,SC SEY,SG SGP,KN SKN,SL SLE,SI SLO,SM SMR,SB SOL,SO SOM,RS SRB,LK SRI,SS SSD,ST STP,SD SUD,CH SUI,SR SUR,SK SVK,SE SWE,
SZ SWZ,SY SYR,TZ TAN,TO TGA,TH THA,TJ TJK,TM TKM,TL TLS,TG TOG,TW TPE,TT TTO,TN TUN,TR TUR,TV TUV,AE UAE,UG UGA,UA UKR,UY URU,US USA,UZ UZB,
VU VAN,VE VEN,VN VIE,VC VIN,YE YEM,ZM ZAM,ZW ZIM,GB-ENG ENG,GB-SCT SCO,GB-WLS WAL,GB-NIR NIR"""
SHORT = {"GB": "Great Britain", "US": "United States", "RU": "Russia", "KR": "South Korea", "KP": "North Korea", "IR": "Iran", "SY": "Syria", "LA": "Laos",
         "VN": "Vietnam", "BO": "Bolivia", "VE": "Venezuela", "TZ": "Tanzania", "MD": "Moldova", "FM": "Micronesia", "CD": "DR Congo", "CG": "Congo",
         "PS": "Palestine", "TW": "Taiwan", "BN": "Brunei", "CZ": "Czechia", "MK": "North Macedonia", "SZ": "Eswatini", "TR": "Türkiye", "CV": "Cape Verde",
         "CI": "Ivory Coast", "VG": "British Virgin Islands", "VI": "US Virgin Islands", "XK": "Kosovo", "HK": "Hong Kong", "CN": "China", "NL": "Netherlands",
         "GB-ENG": "England", "GB-SCT": "Scotland", "GB-WLS": "Wales", "GB-NIR": "Northern Ireland"}
# Where the flag alone gives a poor vest, colours the nation is known for; the cut and pattern stay ours.
KNOWN = {"JAM": ("#f4c81f", "#117a3c", "#141414"), "AUS": ("#f2c11d", "#0f6b45", "#f2c11d"), "NZL": ("#111111", "#ffffff", "#c8102e"),
         "NED": ("#f0731c", "#ffffff", "#21468b"), "ITA": ("#1f6fc4", "#ffffff", "#0b8a45"), "IND": ("#f08a2c", "#ffffff", "#138808"),
         "RSA": ("#0f7a4c", "#f7b718", "#ffffff"), "IRL": ("#169b62", "#ffffff", "#ff883e"), "GER": ("#1b1b1b", "#e0b030", "#c0272d"),
         "GBR": ("#14305c", "#c8232c", "#ffffff"), "USA": ("#22315c", "#d03040", "#ffffff"), "FRA": ("#2447a5", "#ffffff", "#d8232f"),
         "BEL": ("#f2c230", "#1b1b1b", "#c8232c"), "BRA": ("#f3dc2c", "#1a8a44", "#1f4fa8"), "URU": ("#6fb4e3", "#ffffff", "#f4c53d"), "SUI": ("#da291c", "#ffffff", "#ffffff"),
         "KEN": ("#a01c24", "#1a1a1a", "#0a6b2c")}
HERE = os.path.dirname(os.path.abspath(__file__))
HIGH = 144


def colours(image):
    """The flag's main colours, most common first, near ones counted together."""
    found = collections.Counter()
    for pixel in image.convert("RGBA").resize((120, 75), Image.NEAREST).getdata():      # nearest, so that no blends appear
        if pixel[3] > 200:
            found[tuple(pixel[:3])] += 1
    groups = []
    for colour, n in found.most_common():
        for g in groups:
            if sum((a - b) ** 2 for a, b in zip(g[0], colour)) < 9000:
                g[1] += n
                break
        else:
            groups.append([colour, n])
    groups = [g for g in groups if g[1] > 160]
    groups.sort(key=lambda g: -g[1])
    return ["#%02x%02x%02x" % g[0] for g in groups] or ["#ffffff"]


def main(source):
    names = json.load(open(f"{source}/countries.json"))
    os.makedirs(f"{HERE}/../flags", exist_ok=True)
    out = []
    for pair in CODES.replace("\n", "").split(","):
        iso, code = pair.split()
        png = resvg_py.svg_to_bytes(svg_path=f"{source}/svg/{iso.lower()}.svg", height=HIGH * 3)
        image = Image.open(io.BytesIO(bytes(png))).convert("RGBA")
        image = image.resize((round(image.width / 3), HIGH), Image.LANCZOS)
        image.save(f"{HERE}/../flags/{code}.png", optimize=True)
        main_colours = colours(image)
        kit = list(KNOWN.get(code, ())) or main_colours[:3]
        if len(kit) == 1:
            kit.append("#ffffff")
        kit = (kit + kit[-1:])[:3]
        out.append({"code": code, "name": SHORT.get(iso, names.get(iso, iso)), "kit": kit[0], "trim": kit[1], "third": kit[2]})
    out.sort(key=lambda n: n["name"].replace("Å", "A"))
    with open(f"{HERE}/../nations.json", "w") as f:
        f.write("[\n" + ",\n".join("\t" + json.dumps(n, ensure_ascii=False) for n in out) + "\n]\n")
    print(len(out), "nations")


main(sys.argv[1])
