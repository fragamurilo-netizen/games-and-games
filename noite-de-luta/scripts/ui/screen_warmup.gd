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
var _c57: FightJourney
var _c58: FightJudges
var _c59: FightKit
var _c60: FightPlan
var _c61: FightReading
var _c62: FightScreen
var _c63: FightSkills
var _c64: FightStage2D
var _c65: FightTells
var _c66: FightView3D
var _c67: FightWeek
var _c68: Fighter
var _c69: FighterGenerator
var _c70: FighterStage
var _c71: FlagView
var _c72: Fmt
var _c73: Fonts
var _c74: Fortuna
var _c75: GameEmblem
var _c76: GameWorld
var _c77: GenReal
var _c78: GymLogo
var _c79: GymLogoArt
var _c80: GymView
var _c81: HairShape
var _c82: Health
var _c83: HeatBar
var _c84: History
var _c85: Hype
var _c86: I18n
var _c87: IdentityGen
var _c88: Inbox
var _c89: InboxKit
var _c90: InkArt
var _c91: InkStudio
var _c92: IntroOverlay
var _c93: KitGeom
var _c94: KitPattern
var _c95: LeaguePast
var _c96: Leagues
var _c97: Legacy
var _c98: Matchmaker
var _c99: Moment
var _c100: Morale
var _c101: NameGenerator
var _c102: Negotiation
var _c103: Noticiario
var _c104: OfferRead
var _c105: Org
var _c106: OrgBadge
var _c107: OrgEmblems
var _c108: OrgKit
var _c109: OrgLook
var _c110: OrgMarks
var _c111: PastFights
var _c112: PatternTranslation
var _c113: PerfPanel
var _c114: PeriodSheet
var _c115: Persona
var _c116: PlanEditor
var _c117: PlanSheet
var _c118: Portrait
var _c119: PortraitBake
var _c120: PortraitView
var _c121: Press
var _c122: PressKit
var _c123: PromoDeal
var _c124: PromoMarks
var _c125: Promotions
var _c126: Rankings
var _c127: RealPhotoFetcher
var _c128: RealPhotos
var _c129: RealWorld
var _c130: Reality
var _c131: RealitySheet
var _c132: Repute
var _c133: Rig2D
var _c134: RigInk
var _c135: Ringside
var _c136: Rival
var _c137: RivalSheet
var _c138: Rivalry
var _c139: RngUtil
var _c140: RoleSwap
var _c141: RosterKit
var _c142: RosterLook
var _c143: Scenarios
var _c144: ScoreBars
var _c145: Scouting
var _c146: Season
var _c147: SeasonKit
var _c148: SessionHook
var _c149: Sfx
var _c150: Signature
var _c151: Signing
var _c152: Social
var _c153: Sparkline
var _c154: StaffMarket
var _c155: StaffRow
var _c156: StageFX
var _c157: StarsView
var _c158: Styles
var _c159: SubScenes
var _c160: SupportBar
var _c161: SwapSheet
var _c162: TVDeal
var _c163: TalkSheet
var _c164: Team
var _c165: TeamBadge
var _c166: Titles
var _c167: TopBar
var _c168: TouchScroll
var _c169: Trajetoria
var _c170: Tutorial
var _c171: TutorialKit
var _c172: TvGfx
var _c173: UIColors
var _c174: UIKit
var _c175: UILayout
var _c176: UITokens
var _c177: UfcSample
var _c178: UfcTv
var _c179: Venue
var _c180: Vida
var _c181: VisualIdentity
var _c182: Walkout
var _c183: Wardrobe
var _c184: WeekKit
var _c185: WeightPlan
var _c186: WorldGenerator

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
