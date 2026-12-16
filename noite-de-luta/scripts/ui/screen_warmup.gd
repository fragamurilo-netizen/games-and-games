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
var _c34: CompetitionArt
var _c35: ContractSheet
var _c36: Crew
var _c37: DamageMap
var _c38: DashKit
var _c39: DataDB
var _c40: DataTable
var _c41: DecisionSheet
var _c42: Decisions
var _c43: Development
var _c44: DivisionDesk
var _c45: Doping
var _c46: EventKit
var _c47: EventPoster
var _c48: Evolution
var _c49: EvolutionChart
var _c50: FaceFinder
var _c51: FaceGen
var _c52: FacePoints
var _c53: FaceScan
var _c54: FaceShade
var _c55: Facilities
var _c56: Fame
var _c57: FightDamage
var _c58: FightEngine
var _c59: FightEvent
var _c60: FightHud
var _c61: FightJourney
var _c62: FightJudges
var _c63: FightKit
var _c64: FightPlan
var _c65: FightReading
var _c66: FightScreen
var _c67: FightSkills
var _c68: FightStage2D
var _c69: FightStudy
var _c70: FightTells
var _c71: FightView3D
var _c72: FightWeek
var _c73: Fighter
var _c74: FighterGenerator
var _c75: FighterInfo
var _c76: FighterStage
var _c77: FlagView
var _c78: Fmt
var _c79: Fonts
var _c80: Fortuna
var _c81: GameEmblem
var _c82: GameWorld
var _c83: GenReal
var _c84: GymLogo
var _c85: GymLogoArt
var _c86: GymView
var _c87: HairShape
var _c88: Health
var _c89: HeatBar
var _c90: History
var _c91: Hype
var _c92: I18n
var _c93: IdentityGen
var _c94: Inbox
var _c95: InboxKit
var _c96: InkArt
var _c97: InkScan
var _c98: InkStudio
var _c99: IntroOverlay
var _c100: KitGeom
var _c101: KitPattern
var _c102: LeaguePast
var _c103: Leagues
var _c104: Legacy
var _c105: MatchIdeas
var _c106: MatchKit
var _c107: Matchmaker
var _c108: Moment
var _c109: Morale
var _c110: NameGenerator
var _c111: Negotiation
var _c112: Noticiario
var _c113: OfferRead
var _c114: Org
var _c115: OrgBadge
var _c116: OrgEmblems
var _c117: OrgKit
var _c118: OrgLook
var _c119: OrgMarks
var _c120: PastFights
var _c121: PatternTranslation
var _c122: PerfPanel
var _c123: PeriodSheet
var _c124: Persona
var _c125: PhotoLayers
var _c126: PhotoModel
var _c127: PlanEditor
var _c128: PlanSheet
var _c129: Portrait
var _c130: PortraitBake
var _c131: PortraitView
var _c132: Press
var _c133: PressKit
var _c134: PromoDeal
var _c135: PromoMarks
var _c136: Promotions
var _c137: Rankings
var _c138: RealBouts
var _c139: RealOrgs
var _c140: RealPhotoFetcher
var _c141: RealPhotos
var _c142: RealRep
var _c143: RealWorld
var _c144: Reality
var _c145: RealitySheet
var _c146: Repute
var _c147: Rig2D
var _c148: RigInk
var _c149: Ringside
var _c150: Rival
var _c151: RivalSheet
var _c152: Rivalry
var _c153: RngUtil
var _c154: RoleSwap
var _c155: RosterKit
var _c156: RosterLook
var _c157: Scenarios
var _c158: ScoreBars
var _c159: Scouting
var _c160: Season
var _c161: SeasonKit
var _c162: SessionHook
var _c163: Sfx
var _c164: Signature
var _c165: Signing
var _c166: SlantButton
var _c167: Social
var _c168: Sparkline
var _c169: StaffMarket
var _c170: StaffRow
var _c171: StageFX
var _c172: StarsView
var _c173: Styles
var _c174: SubScenes
var _c175: SupportBar
var _c176: SwapSheet
var _c177: TVDeal
var _c178: TalkSheet
var _c179: Team
var _c180: TeamBadge
var _c181: Titles
var _c182: TopBar
var _c183: TouchScroll
var _c184: Trajetoria
var _c185: Tutorial
var _c186: TutorialKit
var _c187: TvGfx
var _c188: UIColors
var _c189: UIKit
var _c190: UILayout
var _c191: UITokens
var _c192: UfcSample
var _c193: UfcTv
var _c194: Venue
var _c195: Vida
var _c196: VisualIdentity
var _c197: Walkout
var _c198: Wardrobe
var _c199: WeekKit
var _c200: WeightPlan
var _c201: WorldGenerator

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
