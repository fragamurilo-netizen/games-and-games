extends RefCounted
## Gerado por tools/gen_screen_warmup.py (não editar à mão). Carregado em segundo plano por
## UIManager.register_main: as classes globais primeiro (o analisador lê cada uma uma vez só)
## e depois as telas, as mais usadas primeiro. Ver o comentário do gerador.

var _c0: Achievements
var _c1: Alumni
var _c2: Anim
var _c3: Apelido
var _c4: AppSettings
var _c5: Archetype
var _c6: Assistant
var _c7: AthleteAnatomy
var _c8: AthleteInk
var _c9: AthleteKit
var _c10: AttrModel
var _c11: Autoloads
var _c12: BaseScreen
var _c13: BeltArt
var _c14: Bio
var _c15: Body3D
var _c16: BodyView
var _c17: BottomNav
var _c18: Bout
var _c19: BrandBackdrop
var _c20: BrandLogo
var _c21: Broadcast
var _c22: Business
var _c23: CageInterview
var _c24: Calendar
var _c25: Camp
var _c26: Card
var _c27: Career
var _c28: CareerKit
var _c29: CareerPlan
var _c30: CareerStats
var _c31: ChampBelt
var _c32: Combate
var _c33: ContractSheet
var _c34: Crew
var _c35: DashKit
var _c36: DataDB
var _c37: DataTable
var _c38: DecisionSheet
var _c39: Decisions
var _c40: Development
var _c41: Doping
var _c42: EventKit
var _c43: EventPoster
var _c44: Evolution
var _c45: EvolutionChart
var _c46: FaceGen
var _c47: FaceShade
var _c48: Facilities
var _c49: Fame
var _c50: FightEngine
var _c51: FightEvent
var _c52: FightHud
var _c53: FightJudges
var _c54: FightKit
var _c55: FightPlan
var _c56: FightReading
var _c57: FightScreen
var _c58: FightStage2D
var _c59: FightTells
var _c60: FightView3D
var _c61: FightWeek
var _c62: Fighter
var _c63: FighterGenerator
var _c64: FighterStage
var _c65: FlagView
var _c66: Fmt
var _c67: Fonts
var _c68: Fortuna
var _c69: GameEmblem
var _c70: GameWorld
var _c71: GenReal
var _c72: GymLogo
var _c73: GymLogoArt
var _c74: GymView
var _c75: HairShape
var _c76: Health
var _c77: HeatBar
var _c78: History
var _c79: Hype
var _c80: I18n
var _c81: IdentityGen
var _c82: Inbox
var _c83: InboxKit
var _c84: InkArt
var _c85: IntroOverlay
var _c86: KitGeom
var _c87: KitPattern
var _c88: LeaguePast
var _c89: Leagues
var _c90: Legacy
var _c91: Matchmaker
var _c92: Moment
var _c93: Morale
var _c94: NameGenerator
var _c95: Negotiation
var _c96: Noticiario
var _c97: OfferRead
var _c98: Org
var _c99: OrgBadge
var _c100: OrgEmblems
var _c101: OrgKit
var _c102: OrgLook
var _c103: OrgMarks
var _c104: PastFights
var _c105: PatternTranslation
var _c106: PerfPanel
var _c107: PeriodSheet
var _c108: Persona
var _c109: PlanEditor
var _c110: PlanSheet
var _c111: Portrait
var _c112: PortraitBake
var _c113: PortraitView
var _c114: Press
var _c115: PressKit
var _c116: PromoDeal
var _c117: PromoMarks
var _c118: Promotions
var _c119: Rankings
var _c120: Reality
var _c121: RealitySheet
var _c122: Repute
var _c123: Rig2D
var _c124: RigInk
var _c125: Rival
var _c126: RivalSheet
var _c127: Rivalry
var _c128: RngUtil
var _c129: RoleSwap
var _c130: RosterKit
var _c131: Scenarios
var _c132: ScoreBars
var _c133: Scouting
var _c134: Season
var _c135: SeasonKit
var _c136: SessionHook
var _c137: Sfx
var _c138: Signature
var _c139: Signing
var _c140: Social
var _c141: Sparkline
var _c142: StaffMarket
var _c143: StaffRow
var _c144: StageFX
var _c145: StarsView
var _c146: Styles
var _c147: SubScenes
var _c148: SupportBar
var _c149: SwapSheet
var _c150: TVDeal
var _c151: TalkSheet
var _c152: Team
var _c153: TeamBadge
var _c154: Titles
var _c155: TopBar
var _c156: TouchScroll
var _c157: Trajetoria
var _c158: Tutorial
var _c159: TutorialKit
var _c160: TvGfx
var _c161: UIColors
var _c162: UIKit
var _c163: UILayout
var _c164: UITokens
var _c165: UfcTv
var _c166: Venue
var _c167: Vida
var _c168: VisualIdentity
var _c169: Walkout
var _c170: Wardrobe
var _c171: WeekKit
var _c172: WeightPlan
var _c173: WorldGenerator

const S_HUB := preload("res://scripts/ui/screens/hub_screen.gd")
const S_ORG_HUB := preload("res://scripts/ui/screens/org_hub_screen.gd")
const S_TEAM := preload("res://scripts/ui/screens/team_screen.gd")
const S_EVENTS := preload("res://scripts/ui/screens/org_events_screen.gd")
const S_RANKINGS := preload("res://scripts/ui/screens/rankings_screen.gd")
const S_TITLES := preload("res://scripts/ui/screens/titles_screen.gd")
const S_ORG := preload("res://scripts/ui/screens/org_screen.gd")
const S_MARKET := preload("res://scripts/ui/screens/market_screen.gd")
const S_GYM := preload("res://scripts/ui/screens/gym_screen.gd")
const S_FIGHTER := preload("res://scripts/ui/screens/fighter_screen.gd")
const S_HUB_WORLD := preload("res://scripts/ui/screens/hub_world_screen.gd")
const S_EVENT := preload("res://scripts/ui/screens/event_screen.gd")
const S_FIGHT_PLAN := preload("res://scripts/ui/screens/fight_plan_screen.gd")
const S_FIGHT := preload("res://scripts/ui/screens/fight_screen.gd")
const S_INBOX := preload("res://scripts/ui/screens/inbox_screen.gd")
const S_OFFER := preload("res://scripts/ui/screens/offer_screen.gd")
const S_ORG_EVENT := preload("res://scripts/ui/screens/org_event_screen.gd")
const S_BOOK := preload("res://scripts/ui/screens/book_screen.gd")
const S_MENU := preload("res://scripts/ui/screens/menu_screen.gd")
const S_NEW_CAREER := preload("res://scripts/ui/screens/new_career_screen.gd")
const S_LOOK := preload("res://scripts/ui/screens/look_screen.gd")
const S_OFFER_SET := preload("res://scripts/ui/screens/offer_set_screen.gd")
const S_CHALLENGE := preload("res://scripts/ui/screens/challenge_screen.gd")
const S_SETTINGS := preload("res://scripts/ui/screens/settings_screen.gd")
const S_CREDITS := preload("res://scripts/ui/screens/credits_screen.gd")
const S_LICENSES := preload("res://scripts/ui/screens/licenses_screen.gd")
const S_ASSISTANT := preload("res://scripts/ui/screens/assistant_screen.gd")
const S_BUSINESS := preload("res://scripts/ui/screens/business_screen.gd")
const S_GYM_LOGO := preload("res://scripts/ui/screens/gym_logo_screen.gd")
const S_COMBATE := preload("res://scripts/ui/screens/combate_screen.gd")
const S_RESULTS := preload("res://scripts/ui/screens/results_screen.gd")
const S_LEGACY := preload("res://scripts/ui/screens/legacy_screen.gd")
const S_COMPETICAO := preload("res://scripts/ui/screens/competition_screen.gd")
const S_HISTORY := preload("res://scripts/ui/screens/history_screen.gd")
const S_SEASON := preload("res://scripts/ui/screens/season_screen.gd")
const S_GALA := preload("res://scripts/ui/screens/gala_screen.gd")
const S_RIVALIDADE := preload("res://scripts/ui/screens/rivalry_screen.gd")
const S_SECOES := preload("res://scripts/ui/screens/sections_screen.gd")
const S_VENUE := preload("res://scripts/ui/screens/venue_screen.gd")
const S_TV := preload("res://scripts/ui/screens/tv_screen.gd")
const S_NIGHT := preload("res://scripts/ui/screens/night_screen.gd")
