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
var _c10: AthleteScan
var _c11: AttrModel
var _c12: Autoloads
var _c13: BaseScreen
var _c14: BeltArt
var _c15: Bio
var _c16: Body3D
var _c17: BodyMap
var _c18: BodyScan
var _c19: BodyView
var _c20: BottomNav
var _c21: Bout
var _c22: BrandBackdrop
var _c23: BrandLogo
var _c24: Broadcast
var _c25: Business
var _c26: CageInterview
var _c27: Calendar
var _c28: Camp
var _c29: Card
var _c30: Career
var _c31: CareerKit
var _c32: CareerPlan
var _c33: CareerStats
var _c34: ChampBelt
var _c35: Combate
var _c36: CompetitionArt
var _c37: ContractSheet
var _c38: Crew
var _c39: DamageMap
var _c40: DashKit
var _c41: DataDB
var _c42: DataTable
var _c43: DecisionSheet
var _c44: Decisions
var _c45: Development
var _c46: DivisionDesk
var _c47: Doping
var _c48: EventKit
var _c49: EventPoster
var _c50: Evolution
var _c51: EvolutionChart
var _c52: FaceFinder
var _c53: FaceGen
var _c54: FacePoints
var _c55: FaceScan
var _c56: FaceShade
var _c57: Facilities
var _c58: Fame
var _c59: FightDamage
var _c60: FightEngine
var _c61: FightEvent
var _c62: FightHud
var _c63: FightJourney
var _c64: FightJudges
var _c65: FightKit
var _c66: FightPlan
var _c67: FightReading
var _c68: FightScreen
var _c69: FightSkills
var _c70: FightStage2D
var _c71: FightStudy
var _c72: FightTells
var _c73: FightView3D
var _c74: FightWeek
var _c75: Fighter
var _c76: FighterGenerator
var _c77: FighterInfo
var _c78: FighterStage
var _c79: FlagView
var _c80: Fmt
var _c81: Fonts
var _c82: Fortuna
var _c83: GameEmblem
var _c84: GameWorld
var _c85: GenReal
var _c86: GymLogo
var _c87: GymLogoArt
var _c88: GymView
var _c89: HairShape
var _c90: Health
var _c91: HeatBar
var _c92: History
var _c93: Hype
var _c94: I18n
var _c95: IdentityGen
var _c96: Inbox
var _c97: InboxKit
var _c98: InkArt
var _c99: InkScan
var _c100: InkStudio
var _c101: IntroOverlay
var _c102: KitGeom
var _c103: KitPattern
var _c104: LeaguePast
var _c105: Leagues
var _c106: Legacy
var _c107: MatchIdeas
var _c108: MatchKit
var _c109: Matchmaker
var _c110: Moment
var _c111: Morale
var _c112: NameGenerator
var _c113: Negotiation
var _c114: Noticiario
var _c115: OfferRead
var _c116: Org
var _c117: OrgBadge
var _c118: OrgEmblems
var _c119: OrgKit
var _c120: OrgLook
var _c121: OrgMarks
var _c122: PastFights
var _c123: PatternTranslation
var _c124: PerfPanel
var _c125: PeriodSheet
var _c126: Persona
var _c127: PhotoLayers
var _c128: PhotoModel
var _c129: PlanEditor
var _c130: PlanSheet
var _c131: Portrait
var _c132: PortraitBake
var _c133: PortraitView
var _c134: Press
var _c135: PressKit
var _c136: PromoDeal
var _c137: PromoMarks
var _c138: Promotions
var _c139: Rankings
var _c140: RealBouts
var _c141: RealOrgs
var _c142: RealPhotoFetcher
var _c143: RealPhotos
var _c144: RealRep
var _c145: RealWorld
var _c146: Reality
var _c147: RealitySheet
var _c148: Repute
var _c149: Rig2D
var _c150: RigInk
var _c151: Ringside
var _c152: Rival
var _c153: RivalSheet
var _c154: Rivalry
var _c155: RngUtil
var _c156: RoleSwap
var _c157: RosterKit
var _c158: RosterLook
var _c159: Scenarios
var _c160: ScoreBars
var _c161: Scouting
var _c162: Season
var _c163: SeasonKit
var _c164: SessionHook
var _c165: Sfx
var _c166: Signature
var _c167: Signing
var _c168: SlantButton
var _c169: Social
var _c170: Sparkline
var _c171: StaffMarket
var _c172: StaffRow
var _c173: StageFX
var _c174: StarsView
var _c175: Styles
var _c176: SubScenes
var _c177: SupportBar
var _c178: SwapSheet
var _c179: TVDeal
var _c180: TalkSheet
var _c181: Team
var _c182: TeamBadge
var _c183: Titles
var _c184: TopBar
var _c185: TouchScroll
var _c186: Trajetoria
var _c187: Tutorial
var _c188: TutorialKit
var _c189: TvGfx
var _c190: UIColors
var _c191: UIKit
var _c192: UILayout
var _c193: UITokens
var _c194: UfcSample
var _c195: UfcTv
var _c196: Venue
var _c197: Vida
var _c198: VisualIdentity
var _c199: Walkout
var _c200: Wardrobe
var _c201: WeekKit
var _c202: WeightPlan
var _c203: WorldGenerator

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
