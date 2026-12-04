from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent.parent
REPO_DIR = TOOLS_DIR.parent
CACHE_DIR = TOOLS_DIR / "cache"
DATA_DIR = TOOLS_DIR / "data"
OUTPUT_FILE = REPO_DIR / "assets" / "data" / "world.json"

SEASON = "2026-27"
SEASON_START = "2026-07-01"
RANDOM_SEED = 27

EA_DATASETS = {
    "fc27": {"ref": "mikedpad/ea-sports-fc27-player-ratings", "file": "players.csv"},
    "fc26": {"ref": "rovnez/fc-26-fifa-26-player-data", "file": "FC26_20250921.csv"},
}
EA_SOURCE = "fc27"

TRANSFERMARKT_URL = "https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/{name}.csv.gz"
TRANSFERMARKT_FILES = ["players", "clubs", "competitions"]

TFF1_WIKI_PAGE = "2026–27 TFF 1. Lig"
LEAGUE_WIKI_PAGES = {
    "tr1": "2026–27 Süper Lig", "tr2": "2026–27 TFF 1. Lig", "en1": "2026–27 Premier League",
    "es1": "2026–27 La Liga", "it1": "2026–27 Serie A", "de1": "2026–27 Bundesliga", "fr1": "2026–27 Ligue 1",
    "pt1": "2026–27 Primeira Liga", "nl1": "2026–27 Eredivisie", "be1": "2026–27 Belgian Pro League",
}
OTHER_CLUBS_WIKI = {
    "Celtic": "Celtic F.C.", "Rangers": "Rangers F.C.", "RB Salzburg": "FC Red Bull Salzburg", "SK Sturm Graz": "SK Sturm Graz",
    "FC Basel 1893": "FC Basel", "BSC Young Boys": "BSC Young Boys", "Slavia Praha": "SK Slavia Prague",
    "Sparta Praha": "AC Sparta Prague", "Viktoria Plzeň": "FC Viktoria Plzeň", "Dinamo Zagreb": "GNK Dinamo Zagreb",
    "Olympiacos FC": "Olympiacos F.C.", "Panathinaikos": "Panathinaikos F.C.", "PAOK FC": "PAOK FC",
    "Shakhtar Donetsk": "FC Shakhtar Donetsk", "Dynamo Kyiv": "FC Dynamo Kyiv", "Ferencvárosi TC": "Ferencvárosi TC",
    "Qarabağ FK": "Qarabağ FK", "PFC Ludogorets": "PFC Ludogorets Razgrad", "FK Bodø/Glimt": "FK Bodø/Glimt",
    "Malmö FF": "Malmö FF", "APOEL FC": "APOEL FC", "Lech Poznań": "Lech Poznań", "Legia Warszawa": "Legia Warsaw",
    "FCSB": "FCSB",
}
CLUB_NAME_ALIASES = {
    "Man Utd": "Manchester United", "Man City": "Manchester City", "Spurs": "Tottenham Hotspur", "Paris SG": "Paris Saint-Germain",
    "Nott'm Forest": "Nottingham Forest", "Wolves": "Wolverhampton Wanderers", "OM": "Marseille", "OL": "Lyon",
    "Atlético de Madrid": "Atlético Madrid", "Athletic Club": "Athletic Bilbao", "Inter": "Inter Milan", "Milan": "AC Milan",
    "Lazio": "Lazio", "Roma": "Roma", "Leverkusen": "Bayer Leverkusen", "M'gladbach": "Borussia Mönchengladbach",
    "R. Union St.-G.": "Union Saint-Gilloise", "Sp. Charleroi": "Charleroi", "STVV": "Sint-Truiden",
    "OH Leuven": "Oud-Heverlee Leuven", "R. Racing Club": "Racing Santander",
    "Milano FC": "AC Milan", "Lombardia FC": "Inter Milan", "Bergamo Calcio": "Atalanta", "Latium": "Lazio",
}
CLUB_DISPLAY_NAMES = {
    "Milano FC": "AC Milan", "Lombardia FC": "Inter", "Bergamo Calcio": "Atalanta", "Latium": "Lazio",
}

LEAGUES = [
    {"id": "tr1", "name": "Süper Lig", "country": "Türkiye", "tier": 1, "playable": True, "source": "ea", "eaLeague": "Trendyol Süper Lig", "tmCompetition": "TR1", "wageFloor": 4000},
    {"id": "tr2", "name": "1. Lig", "country": "Türkiye", "tier": 2, "playable": True, "source": "wiki", "wageFloor": 1500},
    {"id": "en1", "name": "Premier League", "country": "England", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Premier League", "tmCompetition": "GB1", "wageFloor": 15000},
    {"id": "es1", "name": "La Liga", "country": "Spain", "tier": 1, "playable": False, "source": "ea", "eaLeague": "LALIGA EA SPORTS", "tmCompetition": "ES1", "wageFloor": 6000},
    {"id": "it1", "name": "Serie A", "country": "Italy", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Serie A Enilive", "tmCompetition": "IT1", "wageFloor": 6000},
    {"id": "de1", "name": "Bundesliga", "country": "Germany", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Bundesliga", "tmCompetition": "L1", "wageFloor": 7000},
    {"id": "fr1", "name": "Ligue 1", "country": "France", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Ligue 1 McDonald's", "tmCompetition": "FR1", "wageFloor": 5000},
    {"id": "pt1", "name": "Liga Portugal", "country": "Portugal", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Liga Portugal", "tmCompetition": "PO1", "wageFloor": 2000},
    {"id": "nl1", "name": "Eredivisie", "country": "Netherlands", "tier": 1, "playable": False, "source": "ea", "eaLeague": "Eredivisie", "tmCompetition": "NL1", "wageFloor": 3000},
    {"id": "be1", "name": "Pro League", "country": "Belgium", "tier": 1, "playable": False, "source": "ea", "eaLeague": "1A Pro League", "tmCompetition": "BE1", "wageFloor": 2500},
]

OTHER_CLUBS_LEAGUE = {"id": "other", "name": "Diğer kulüpler", "country": None, "tier": 0, "playable": False, "source": "ea", "pool": True, "wageFloor": 2000}
POOL_COUNTRIES = {
    "Scotland": ("Scottish Premiership", 6, "2026–27 Scottish Premiership"),
    "Austria": ("Ö. Bundesliga", 6, "2026–27 Austrian Football Bundesliga"),
    "Switzerland": ("Brack Super League", 6, "2026–27 Swiss Super League"),
    "Greece": ("Hellas Liga", 4, "2026–27 Super League Greece"),
    "Czech Republic": ("Česká Liga", 3, "2026–27 Czech First League"),
    "Croatia": ("Liga Hrvatska", 2, "2026–27 Croatian Football League"),
    "Ukraine": ("Ukrayina Liha", 2, "2026–27 Ukrainian Premier League"),
    "Poland": ("Ekstraklasa", 6, "2026–27 Ekstraklasa"),
    "Norway": ("Eliteserien", 5, "2026 Eliteserien"),
    "Sweden": ("Allsvenskan", 5, "2026 Allsvenskan"),
    "Romania": ("SUPERLIGA", 5, "2026–27 Liga I"),
    "Cyprus": ("Liga Cyprus", 2, "2026–27 Cypriot First Division"),
    "Hungary": ("Magyar Liga", 1, "2026–27 Nemzeti Bajnokság I"),
    "Azerbaijan": ("Liga Azerbaijan", 1, "2026–27 Azerbaijan Premier League"),
    "Bulgaria": ("Liga Bulgaria", 1, "2026–27 First Professional Football League (Bulgaria)"),
}

OUTFIELD_ATTRIBUTES = [
    "finishing", "longShots", "passing", "crossing", "dribbling", "firstTouch", "heading",
    "tackling", "marking", "positioning", "vision", "composure", "pace", "physical",
]
GOALKEEPER_ATTRIBUTES = [
    "reflexes", "handling", "oneOnOne", "aerial", "positioning", "distribution", "kicking", "leadership",
]

POSITIONS = ["GK", "CB", "FB", "DM", "CM", "AM", "W", "ST"]

EA_POSITION_MAP = {
    "GK": "GK", "CB": "CB", "LB": "FB", "RB": "FB", "LWB": "FB", "RWB": "FB",
    "CDM": "DM", "CM": "CM", "CAM": "AM", "LM": "W", "RM": "W", "LW": "W", "RW": "W",
    "CF": "ST", "ST": "ST",
}

TM_SUB_POSITION_MAP = {
    "Goalkeeper": "GK", "Centre-Back": "CB", "Left-Back": "FB", "Right-Back": "FB",
    "Defensive Midfield": "DM", "Central Midfield": "CM", "Attacking Midfield": "AM",
    "Left Midfield": "W", "Right Midfield": "W", "Left Winger": "W", "Right Winger": "W",
    "Centre-Forward": "ST", "Second Striker": "ST",
}

WIKI_POSITION_SPLIT = {
    "GK": {"GK": 1},
    "DF": {"CB": 0.55, "FB": 0.45},
    "MF": {"DM": 0.25, "CM": 0.35, "AM": 0.2, "W": 0.2},
    "FW": {"ST": 0.6, "W": 0.4},
}

POSITION_WEIGHTS = {
    "GK": {"reflexes": 3, "oneOnOne": 2, "handling": 2, "positioning": 2, "aerial": 1.5, "distribution": 1, "kicking": 0.5, "leadership": 1},
    "CB": {"marking": 3, "tackling": 3, "heading": 3, "positioning": 2, "physical": 2, "pace": 1.5, "composure": 1, "passing": 1, "firstTouch": 0.5},
    "FB": {"pace": 3, "tackling": 2.5, "marking": 2, "crossing": 2, "physical": 2, "positioning": 1.5, "passing": 1, "dribbling": 1, "firstTouch": 0.5},
    "DM": {"tackling": 3, "positioning": 2.5, "passing": 2.5, "marking": 2, "physical": 2, "composure": 1.5, "vision": 1, "firstTouch": 1, "heading": 1},
    "CM": {"passing": 3, "vision": 2.5, "firstTouch": 2, "physical": 2, "composure": 1.5, "positioning": 1.5, "tackling": 1.5, "dribbling": 1, "longShots": 1},
    "AM": {"vision": 3, "passing": 2.5, "dribbling": 2.5, "firstTouch": 2, "longShots": 1.5, "finishing": 1.5, "composure": 1.5, "pace": 1},
    "W": {"pace": 3, "dribbling": 3, "crossing": 2.5, "firstTouch": 1.5, "finishing": 1.5, "passing": 1, "vision": 1, "physical": 1},
    "ST": {"finishing": 3.5, "composure": 2, "positioning": 2, "pace": 2, "heading": 1.5, "firstTouch": 1.5, "physical": 1.5, "dribbling": 1, "longShots": 0.5},
}

EA_SCALE_LOW = 25
EA_SCALE_HIGH = 95

TFF1_LEVEL_BELOW_SUPER_LIG = 1.0
GENERATED_ATTRIBUTE_SPREAD = 1.6
GENERATED_PLAYER_SPREAD = 1.1

FACILITIES = ["training", "youth", "medical", "analysis", "scouting"]
FACILITY_MAX_LEVEL = 5
STAFF_ROLES = {
    "coaches": (2, 8),
    "goalkeepingCoaches": (1, 2),
    "fitnessCoaches": (1, 3),
    "analysts": (0, 4),
    "scouts": (1, 8),
    "physios": (1, 4),
}
