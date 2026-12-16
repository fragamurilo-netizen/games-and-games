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
var _c17: BodyScan
var _c18: BodyView
var _c19: BottomNav
var _c20: Bout
var _c21: BrandBackdrop
var _c22: BrandLogo
var _c23: Broadcast
var _c24: Business
var _c25: CageInterview
var _c26: Calendar
var _c27: Camp
var _c28: Card
var _c29: Career
var _c30: CareerKit
var _c31: CareerPlan
var _c32: CareerStats
var _c33: ChampBelt
var _c34: Combate
var _c35: CompetitionArt
var _c36: ContractSheet
var _c37: Crew
var _c38: DamageMap
var _c39: DashKit
var _c40: DataDB
var _c41: DataTable
var _c42: DecisionSheet
var _c43: Decisions
var _c44: Development
var _c45: DivisionDesk
var _c46: Doping
var _c47: EventKit
var _c48: EventPoster
var _c49: Evolution
var _c50: EvolutionChart
var _c51: FaceFinder
var _c52: FaceGen
var _c53: FacePoints
var _c54: FaceScan
var _c55: FaceShade
var _c56: Facilities
var _c57: Fame
var _c58: FightDamage
var _c59: FightEngine
var _c60: FightEvent
var _c61: FightHud
var _c62: FightJourney
var _c63: FightJudges
var _c64: FightKit
var _c65: FightPlan
var _c66: FightReading
var _c67: FightScreen
var _c68: FightSkills
var _c69: FightStage2D
var _c70: FightStudy
var _c71: FightTells
var _c72: FightView3D
var _c73: FightWeek
var _c74: Fighter
var _c75: FighterGenerator
var _c76: FighterInfo
var _c77: FighterStage
var _c78: FlagView
var _c79: Fmt
var _c80: Fonts
var _c81: Fortuna
var _c82: GameEmblem
var _c83: GameWorld
var _c84: GenReal
var _c85: GymLogo
var _c86: GymLogoArt
var _c87: GymView
var _c88: HairShape
var _c89: Health
var _c90: HeatBar
var _c91: History
var _c92: Hype
var _c93: I18n
var _c94: IdentityGen
var _c95: Inbox
var _c96: InboxKit
var _c97: InkArt
var _c98: InkScan
var _c99: InkStudio
var _c100: IntroOverlay
var _c101: KitGeom
var _c102: KitPattern
var _c103: LeaguePast
var _c104: Leagues
var _c105: Legacy
var _c106: MatchIdeas
var _c107: MatchKit
var _c108: Matchmaker
var _c109: Moment
var _c110: Morale
var _c111: NameGenerator
var _c112: Negotiation
var _c113: Noticiario
var _c114: OfferRead
var _c115: Org
var _c116: OrgBadge
var _c117: OrgEmblems
var _c118: OrgKit
var _c119: OrgLook
var _c120: OrgMarks
var _c121: PastFights
var _c122: PatternTranslation
var _c123: PerfPanel
var _c124: PeriodSheet
var _c125: Persona
var _c126: PhotoLayers
var _c127: PhotoModel
var _c128: PlanEditor
var _c129: PlanSheet
var _c130: Portrait
var _c131: PortraitBake
var _c132: PortraitView
var _c133: Press
var _c134: PressKit
var _c135: PromoDeal
var _c136: PromoMarks
var _c137: Promotions
var _c138: Rankings
var _c139: RealBouts
var _c140: RealOrgs
var _c141: RealPhotoFetcher
var _c142: RealPhotos
var _c143: RealRep
var _c144: RealWorld
var _c145: Reality
var _c146: RealitySheet
var _c147: Repute
var _c148: Rig2D
var _c149: RigInk
var _c150: Ringside
var _c151: Rival
var _c152: RivalSheet
var _c153: Rivalry
var _c154: RngUtil
var _c155: RoleSwap
var _c156: RosterKit
var _c157: RosterLook
var _c158: Scenarios
var _c159: ScoreBars
var _c160: Scouting
var _c161: Season
var _c162: SeasonKit
var _c163: SessionHook
var _c164: Sfx
var _c165: Signature
var _c166: Signing
var _c167: SlantButton
var _c168: Social
var _c169: Sparkline
var _c170: StaffMarket
var _c171: StaffRow
var _c172: StageFX
var _c173: StarsView
var _c174: Styles
var _c175: SubScenes
var _c176: SupportBar
var _c177: SwapSheet
var _c178: TVDeal
var _c179: TalkSheet
var _c180: Team
var _c181: TeamBadge
var _c182: Titles
var _c183: TopBar
var _c184: TouchScroll
var _c185: Trajetoria
var _c186: Tutorial
var _c187: TutorialKit
var _c188: TvGfx
var _c189: UIColors
var _c190: UIKit
var _c191: UILayout
var _c192: UITokens
var _c193: UfcSample
var _c194: UfcTv
var _c195: Venue
var _c196: Vida
var _c197: VisualIdentity
var _c198: Walkout
var _c199: Wardrobe
var _c200: WeekKit
var _c201: WeightPlan
var _c202: WorldGenerator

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
const S_BOXING := preload("res://scripts/ui/screens/boxing_screen.gd")
const S_BOXING_FIGHT := preload("res://scripts/ui/screens/boxing_fight_screen.gd")
const S_NEW_CAREER := preload("res://scripts/ui/screens/new_career_screen.gd")
const S_TALENTOS := preload("res://scripts/ui/screens/talent_screen.gd")
const S_PERFIS_MMA := preload("res://scripts/ui/screens/athlete_files_screen.gd")
const S_UFC_ROSTER := preload("res://scripts/ui/screens/ufc_roster_screen.gd")
const S_LOOK := preload("res://scripts/ui/screens/look_screen.gd")
const S_PHOTO_REF := preload("res://scripts/ui/screens/photo_reference_screen.gd")
const S_INK_REFERENCE := preload("res://scripts/ui/screens/ink_reference_screen.gd")
const S_PHOTO_GALLERY := preload("res://scripts/ui/screens/photo_gallery_screen.gd")
const S_SCOUT := preload("res://scripts/ui/screens/scout_screen.gd")
const S_OFFER_SET := preload("res://scripts/ui/screens/offer_set_screen.gd")
const S_CHALLENGE := preload("res://scripts/ui/screens/challenge_screen.gd")
const S_SETTINGS := preload("res://scripts/ui/screens/settings_screen.gd")
const S_CAREER_EDITOR := preload("res://scripts/ui/screens/career_editor_screen.gd")
const S_CREDITS := preload("res://scripts/ui/screens/credits_screen.gd")
const S_LICENSES := preload("res://scripts/ui/screens/licenses_screen.gd")
const S_ASSISTANT := preload("res://scripts/ui/screens/assistant_screen.gd")
const S_BUSINESS := preload("res://scripts/ui/screens/business_screen.gd")
const S_GYM_LOGO := preload("res://scripts/ui/screens/gym_logo_screen.gd")
const S_COMBATE := preload("res://scripts/ui/screens/combate_screen.gd")
const S_RESULTS := preload("res://scripts/ui/screens/results_screen.gd")
const S_HIGHLIGHTS := preload("res://scripts/ui/screens/highlights_screen.gd")
const S_TV_SPECIALS := preload("res://scripts/ui/screens/tv_specials_screen.gd")
const S_REPLAY := preload("res://scripts/ui/screens/replay_screen.gd")
const S_LEGACY := preload("res://scripts/ui/screens/legacy_screen.gd")
const S_COMPETICAO := preload("res://scripts/ui/screens/competition_screen.gd")
const S_CIRCUITO := preload("res://scripts/ui/screens/circuit_screen.gd")
const S_HISTORY := preload("res://scripts/ui/screens/history_screen.gd")
const S_SEASON := preload("res://scripts/ui/screens/season_screen.gd")
const S_GALA := preload("res://scripts/ui/screens/gala_screen.gd")
const S_RIVALIDADE := preload("res://scripts/ui/screens/rivalry_screen.gd")
const S_SECOES := preload("res://scripts/ui/screens/sections_screen.gd")
const S_VENUE := preload("res://scripts/ui/screens/venue_screen.gd")
const S_TV := preload("res://scripts/ui/screens/tv_screen.gd")
const S_NIGHT := preload("res://scripts/ui/screens/night_screen.gd")
