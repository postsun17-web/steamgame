class_name Balance
extends RefCounted
## Every tunable number of the simulation lives here so balance passes touch one file.

# ---- Time -----------------------------------------------------------------------------
const TICKS_PER_SECOND := 10          # at 1x speed
const TICKS_PER_DAY := 10
const DAYS_PER_MONTH := 30            # 30 real seconds per game month at 1x
const MONTHS_PER_YEAR := 12
const SPEEDS: Array[int] = [0, 1, 2, 3, 5, 10]

# ---- Start ----------------------------------------------------------------------------
const START_MONEY := 5000
const START_POP := 30
const START_FOOD := 300
const START_WOOD := 100
const START_STONE := 50
const START_SENTIMENT := 75.0

# ---- Construction ---------------------------------------------------------------------
const ROAD_COST := 4
const PAVED_ROAD_COST := 12
const PAVED_ROAD_STONE := 1
const BRIDGE_COST := 40
const BRIDGE_WOOD := 4
const CLEAR_COST := 2                 # clearing one forest tile
const REFUND_RATIO := 0.5
const UNDO_REFUND_RATIO := 1.0
const UNDO_WINDOW_TICKS := 200        # an undo within 20 s refunds in full

# ---- Walkers --------------------------------------------------------------------------
const WALK_SPEED := 0.2               # tiles per tick (2 tiles per second at 1x)
const PORTER_SPEED := 0.16
const ROAM_STEPS := 26                # tiles a service walker roams before turning home
const SERVICE_REACH := 2              # tiles on each side of the road a walker serves
const SERVICE_DAYS := 90              # how long one visit keeps a service alive (3 months)
const ROAMER_COOLDOWN_DAYS := 3
const ROAM_LOOKAHEAD := 10             # road tiles a service walker looks ahead for buildings to serve
const PORTER_LOAD := 40
const VENDOR_BUY := 80                # food a market buyer fetches per trip
const MAX_VISIBLE_STROLLERS := 140

# ---- Wells ----------------------------------------------------------------------------
const WELL_RADIUS := 4

# ---- People ---------------------------------------------------------------------------
const WORKER_RATIO := 0.52            # share of residents who work
const FOOD_PER_PERSON_MONTH := 1.0
const HOUSE_FOOD_MONTHS := 3.0        # a vendor fills a house up to this many months
const IMMIGRANT_GROUP := 4
const IMMIGRATION_INTERVAL_DAYS := 3
const BIRTH_RATE_MONTH := 0.004
const DEATH_RATE_MONTH := 0.003
const EVOLVE_CHECK_DAYS := 5
const DEVOLVE_GRACE_DAYS := 60

# ---- Finance --------------------------------------------------------------------------
const BASE_TAX_RATE := 7              # percent; tax table values are quoted at this rate
const TAX_MIN := 0
const TAX_MAX := 25
const WAGE_DEFAULT := 12              # coins per 10 workers per month
const LOAN_INTEREST_YEAR := 0.1
const DEBT_LIMIT := -5000

# ---- Sentiment ------------------------------------------------------------------------
const SENTIMENT_DRIFT_MONTH := 6.0    # max points sentiment moves toward its target per month

# ---- Farming calendar (months are 1..12) ----------------------------------------------
const PADDY_PLANT_MONTH := 4
const PADDY_HARVEST_MONTH := 10
const FIELD_HARVEST_MONTHS: Array[int] = [6, 10]

# ---- Water works and roads ------------------------------------------------------------
const RESERVOIR_RADIUS := 7
const CANAL_REACH := 2                # tiles a flowing canal waters on each side
const IRRIGATION_BONUS := 0.2         # soil quality added to farms a canal reaches
const ROAD_OFFICE_RADIUS := 10
const ROAD_OFFICE_SPEED := 1.25       # walkers on maintained roads
const PAVED_SPEED := 1.2

# ---- Workshops ------------------------------------------------------------------------
const INPUT_BATCHES := 3              # batches of raw material a workshop keeps on hand
const TOOLS_CAP := 60
const TOOLS_PER_HARVEST := 2
const TOOLS_BONUS := 1.3              # harvest multiplier when farm tools are available
const MATERIALS_CAP := 200
const MATERIALS_PER_COINS := 40       # one unit of building material per this many coins
const MATERIALS_DISCOUNT := 0.2       # coin cost saved when materials are on hand
const ORCHARD_HARVEST_MONTH := 9

# ---- Household goods ------------------------------------------------------------------
const CLOTH_PER_PERSON_MONTH := 0.08
const POTTERY_PER_PERSON_MONTH := 0.04
const HOUSE_GOODS_MONTHS := 3.0
const SHOP_MARGIN := 0.5              # share of the base price the city earns per sale
const TAVERN_INCOME := 0.3            # coins per served resident per month
const TAX_OFFICE_BONUS := 0.3         # extra tax from houses a collector visits

# ---- Fire and crime -------------------------------------------------------------------
const FIRE_WARN_RISK := 50.0          # the building is flagged and the city is warned
const FIRE_START_RISK := 75.0         # above this a fire can break out
const FIRE_CHANCE_PER_POINT := 0.006  # monthly chance per point of risk above FIRE_START_RISK
const HOUSE_FIRE_BASE := 1.0
const THEFT_CHANCE_MONTH := 0.02

# ---- Loans and festivals --------------------------------------------------------------
const LOAN_UNIT := 2000
const LOAN_MAX_UNITS := 3
const FESTIVAL_COST := 200
const FESTIVAL_FOOD := 60
const FESTIVAL_SENTIMENT := 8.0
const FESTIVAL_COOLDOWN_MONTHS := 12

# ---- Defence --------------------------------------------------------------------------
const WEAPONS_CAP := 80
const SOLDIER_COST := 15              # coins to arm and enlist one man
const SOLDIER_UPKEEP := 2             # coins per soldier per month
const SQUAD_SIZE := 12
const RECRUIT_DAYS := 3               # days per recruit at a fully staffed barracks
