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
var _c14: BeltBook
var _c15: Bio
var _c16: Bmf
var _c17: Body3D
var _c18: BodyMap
var _c19: BodyScan
var _c20: BodyView
var _c21: BottomNav
var _c22: Bout
var _c23: BrandBackdrop
var _c24: BrandLogo
var _c25: Broadcast
var _c26: Business
var _c27: CageInterview
var _c28: Calendar
var _c29: Camp
var _c30: Card
var _c31: Career
var _c32: CareerKit
var _c33: CareerPlan
var _c34: CareerStats
var _c35: ChampBelt
var _c36: Combate
var _c37: CompetitionArt
var _c38: ContractSheet
var _c39: Crew
var _c40: DamageMap
var _c41: DashKit
var _c42: DataDB
var _c43: DataTable
var _c44: DecisionSheet
var _c45: Decisions
var _c46: Development
var _c47: DivisionDesk
var _c48: Doping
var _c49: EventKit
var _c50: EventPoster
var _c51: Evolution
var _c52: EvolutionChart
var _c53: FaceFinder
var _c54: FaceGen
var _c55: FacePoints
var _c56: FaceScan
var _c57: FaceShade
var _c58: Facilities
var _c59: Fame
var _c60: FightDamage
var _c61: FightEngine
var _c62: FightEvent
var _c63: FightHud
var _c64: FightJourney
var _c65: FightJudges
var _c66: FightKit
var _c67: FightPlan
var _c68: FightReading
var _c69: FightScreen
var _c70: FightSkills
var _c71: FightStage2D
var _c72: FightStudy
var _c73: FightTells
var _c74: FightView3D
var _c75: FightWeek
var _c76: Fighter
var _c77: FighterGenerator
var _c78: FighterInfo
var _c79: FighterStage
var _c80: FlagView
var _c81: Fmt
var _c82: Fonts
var _c83: Fortuna
var _c84: GameEmblem
var _c85: GameWorld
var _c86: GenReal
var _c87: GymLogo
var _c88: GymLogoArt
var _c89: GymView
var _c90: HairShape
var _c91: Health
var _c92: HeatBar
var _c93: History
var _c94: Hype
var _c95: I18n
var _c96: IdentityGen
var _c97: Inbox
var _c98: InboxKit
var _c99: InkArt
var _c100: InkScan
var _c101: InkStudio
var _c102: IntroOverlay
var _c103: KitGeom
var _c104: KitPattern
var _c105: LeaguePast
var _c106: Leagues
var _c107: Legacy
var _c108: MatchIdeas
var _c109: MatchKit
var _c110: Matchmaker
var _c111: Moment
var _c112: Morale
var _c113: NameGenerator
var _c114: Negotiation
var _c115: Noticiario
var _c116: OfferRead
var _c117: Org
var _c118: OrgBadge
var _c119: OrgEmblems
var _c120: OrgKit
var _c121: OrgLook
var _c122: OrgMarks
var _c123: PastFights
var _c124: PatternTranslation
var _c125: PerfPanel
var _c126: PeriodSheet
var _c127: Persona
var _c128: PhotoLayers
var _c129: PhotoModel
var _c130: PlanEditor
var _c131: PlanSheet
var _c132: Portrait
var _c133: PortraitBake
var _c134: PortraitView
var _c135: Press
var _c136: PressKit
var _c137: PromoDeal
var _c138: PromoMarks
var _c139: Promotions
var _c140: Rankings
var _c141: RealBouts
var _c142: RealOrgs
var _c143: RealPhotoFetcher
var _c144: RealPhotos
var _c145: RealRep
var _c146: RealWorld
var _c147: Reality
var _c148: RealitySheet
var _c149: Repute
var _c150: Rig2D
var _c151: RigInk
var _c152: Ringside
var _c153: Rival
var _c154: RivalSheet
var _c155: Rivalry
var _c156: RngUtil
var _c157: RoleSwap
var _c158: RosterKit
var _c159: RosterLook
var _c160: Scenarios
var _c161: ScoreBars
var _c162: Scouting
var _c163: Season
var _c164: SeasonKit
var _c165: SessionHook
var _c166: Sfx
var _c167: Signature
var _c168: Signing
var _c169: SlantButton
var _c170: Social
var _c171: Sparkline
var _c172: StaffMarket
var _c173: StaffRow
var _c174: StageFX
var _c175: StarsView
var _c176: Styles
var _c177: SubScenes
var _c178: Superfight
var _c179: SupportBar
var _c180: SwapSheet
var _c181: TVDeal
var _c182: TalkSheet
var _c183: Team
var _c184: TeamBadge
var _c185: Titles
var _c186: TopBar
var _c187: TouchScroll
var _c188: Trajetoria
var _c189: Tutorial
var _c190: TutorialKit
var _c191: TvGfx
var _c192: UIColors
var _c193: UIKit
var _c194: UILayout
var _c195: UITokens
var _c196: UfcPath
var _c197: UfcSample
var _c198: UfcTv
var _c199: Venue
var _c200: Vida
var _c201: VisualIdentity
var _c202: Walkout
var _c203: Wardrobe
var _c204: WeekKit
var _c205: WeightPlan
var _c206: WorldGenerator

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
