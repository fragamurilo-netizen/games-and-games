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
var _c16: BodyMap
var _c17: BodyView
var _c18: BottomNav
var _c19: Bout
var _c20: BrandBackdrop
var _c21: BrandLogo
var _c22: Broadcast
var _c23: Business
var _c24: CageInterview
var _c25: Calendar
var _c26: Camp
var _c27: Card
var _c28: Career
var _c29: CareerKit
var _c30: CareerPlan
var _c31: CareerStats
var _c32: ChampBelt
var _c33: Combate
var _c34: ContractSheet
var _c35: Crew
var _c36: DamageMap
var _c37: DashKit
var _c38: DataDB
var _c39: DataTable
var _c40: DecisionSheet
var _c41: Decisions
var _c42: Development
var _c43: DivisionDesk
var _c44: Doping
var _c45: EventKit
var _c46: EventPoster
var _c47: Evolution
var _c48: EvolutionChart
var _c49: FaceGen
var _c50: FaceShade
var _c51: Facilities
var _c52: Fame
var _c53: FightDamage
var _c54: FightEngine
var _c55: FightEvent
var _c56: FightHud
var _c57: FightJudges
var _c58: FightKit
var _c59: FightPlan
var _c60: FightReading
var _c61: FightScreen
var _c62: FightSkills
var _c63: FightStage2D
var _c64: FightTells
var _c65: FightView3D
var _c66: FightWeek
var _c67: Fighter
var _c68: FighterGenerator
var _c69: FighterStage
var _c70: FlagView
var _c71: Fmt
var _c72: Fonts
var _c73: Fortuna
var _c74: GameEmblem
var _c75: GameWorld
var _c76: GenReal
var _c77: GymLogo
var _c78: GymLogoArt
var _c79: GymView
var _c80: HairShape
var _c81: Health
var _c82: HeatBar
var _c83: History
var _c84: Hype
var _c85: I18n
var _c86: IdentityGen
var _c87: Inbox
var _c88: InboxKit
var _c89: InkArt
var _c90: InkStudio
var _c91: IntroOverlay
var _c92: KitGeom
var _c93: KitPattern
var _c94: LeaguePast
var _c95: Leagues
var _c96: Legacy
var _c97: Matchmaker
var _c98: Moment
var _c99: Morale
var _c100: NameGenerator
var _c101: Negotiation
var _c102: Noticiario
var _c103: OfferRead
var _c104: Org
var _c105: OrgBadge
var _c106: OrgEmblems
var _c107: OrgKit
var _c108: OrgLook
var _c109: OrgMarks
var _c110: PastFights
var _c111: PatternTranslation
var _c112: PerfPanel
var _c113: PeriodSheet
var _c114: Persona
var _c115: PlanEditor
var _c116: PlanSheet
var _c117: Portrait
var _c118: PortraitBake
var _c119: PortraitView
var _c120: Press
var _c121: PressKit
var _c122: PromoDeal
var _c123: PromoMarks
var _c124: Promotions
var _c125: Rankings
var _c126: RealPhotoFetcher
var _c127: RealPhotos
var _c128: RealWorld
var _c129: Reality
var _c130: RealitySheet
var _c131: Repute
var _c132: Rig2D
var _c133: RigInk
var _c134: Ringside
var _c135: Rival
var _c136: RivalSheet
var _c137: Rivalry
var _c138: RngUtil
var _c139: RoleSwap
var _c140: RosterKit
var _c141: RosterLook
var _c142: Scenarios
var _c143: ScoreBars
var _c144: Scouting
var _c145: Season
var _c146: SeasonKit
var _c147: SessionHook
var _c148: Sfx
var _c149: Signature
var _c150: Signing
var _c151: Social
var _c152: Sparkline
var _c153: StaffMarket
var _c154: StaffRow
var _c155: StageFX
var _c156: StarsView
var _c157: Styles
var _c158: SubScenes
var _c159: SupportBar
var _c160: SwapSheet
var _c161: TVDeal
var _c162: TalkSheet
var _c163: Team
var _c164: TeamBadge
var _c165: Titles
var _c166: TopBar
var _c167: TouchScroll
var _c168: Trajetoria
var _c169: Tutorial
var _c170: TutorialKit
var _c171: TvGfx
var _c172: UIColors
var _c173: UIKit
var _c174: UILayout
var _c175: UITokens
var _c176: UfcSample
var _c177: UfcTv
var _c178: Venue
var _c179: Vida
var _c180: VisualIdentity
var _c181: Walkout
var _c182: Wardrobe
var _c183: WeekKit
var _c184: WeightPlan
var _c185: WorldGenerator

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
