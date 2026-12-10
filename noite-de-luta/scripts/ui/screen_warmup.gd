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
var _c23: Calendar
var _c24: Camp
var _c25: Card
var _c26: Career
var _c27: CareerKit
var _c28: CareerPlan
var _c29: CareerStats
var _c30: ChampBelt
var _c31: Combate
var _c32: ContractSheet
var _c33: Crew
var _c34: DashKit
var _c35: DataDB
var _c36: DataTable
var _c37: DecisionSheet
var _c38: Decisions
var _c39: Development
var _c40: Doping
var _c41: EventKit
var _c42: EventPoster
var _c43: Evolution
var _c44: EvolutionChart
var _c45: FaceGen
var _c46: FaceShade
var _c47: Facilities
var _c48: Fame
var _c49: FightEngine
var _c50: FightEvent
var _c51: FightHud
var _c52: FightJudges
var _c53: FightKit
var _c54: FightPlan
var _c55: FightReading
var _c56: FightScreen
var _c57: FightStage2D
var _c58: FightTells
var _c59: FightView3D
var _c60: FightWeek
var _c61: Fighter
var _c62: FighterGenerator
var _c63: FighterStage
var _c64: FlagView
var _c65: Fmt
var _c66: Fonts
var _c67: Fortuna
var _c68: GameEmblem
var _c69: GameWorld
var _c70: GenReal
var _c71: GymLogo
var _c72: GymLogoArt
var _c73: GymView
var _c74: HairShape
var _c75: Health
var _c76: HeatBar
var _c77: History
var _c78: Hype
var _c79: I18n
var _c80: IdentityGen
var _c81: Inbox
var _c82: InboxKit
var _c83: InkArt
var _c84: IntroOverlay
var _c85: KitGeom
var _c86: KitPattern
var _c87: LeaguePast
var _c88: Leagues
var _c89: Legacy
var _c90: Matchmaker
var _c91: Moment
var _c92: Morale
var _c93: NameGenerator
var _c94: Negotiation
var _c95: Noticiario
var _c96: OfferRead
var _c97: Org
var _c98: OrgBadge
var _c99: OrgEmblems
var _c100: OrgKit
var _c101: OrgLook
var _c102: OrgMarks
var _c103: PastFights
var _c104: PatternTranslation
var _c105: PerfPanel
var _c106: PeriodSheet
var _c107: Persona
var _c108: PlanEditor
var _c109: PlanSheet
var _c110: Portrait
var _c111: PortraitView
var _c112: Press
var _c113: PressKit
var _c114: PromoDeal
var _c115: PromoMarks
var _c116: Promotions
var _c117: Rankings
var _c118: Reality
var _c119: RealitySheet
var _c120: Repute
var _c121: Rig2D
var _c122: Rival
var _c123: RivalSheet
var _c124: Rivalry
var _c125: RngUtil
var _c126: RoleSwap
var _c127: RosterKit
var _c128: Scenarios
var _c129: ScoreBars
var _c130: Scouting
var _c131: Season
var _c132: SeasonKit
var _c133: SessionHook
var _c134: Sfx
var _c135: Signature
var _c136: Signing
var _c137: Social
var _c138: Sparkline
var _c139: StaffMarket
var _c140: StaffRow
var _c141: StageFX
var _c142: StarsView
var _c143: Styles
var _c144: SubScenes
var _c145: SupportBar
var _c146: SwapSheet
var _c147: TVDeal
var _c148: TalkSheet
var _c149: Team
var _c150: TeamBadge
var _c151: Titles
var _c152: TopBar
var _c153: TouchScroll
var _c154: Trajetoria
var _c155: Tutorial
var _c156: TutorialKit
var _c157: TvGfx
var _c158: UIColors
var _c159: UIKit
var _c160: UILayout
var _c161: UITokens
var _c162: UfcTv
var _c163: Venue
var _c164: Vida
var _c165: VisualIdentity
var _c166: Wardrobe
var _c167: WeekKit
var _c168: WeightPlan
var _c169: WorldGenerator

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
