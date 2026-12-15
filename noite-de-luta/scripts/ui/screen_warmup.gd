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
var _c49: FaceFinder
var _c50: FaceGen
var _c51: FacePoints
var _c52: FaceShade
var _c53: Facilities
var _c54: Fame
var _c55: FightDamage
var _c56: FightEngine
var _c57: FightEvent
var _c58: FightHud
var _c59: FightJourney
var _c60: FightJudges
var _c61: FightKit
var _c62: FightPlan
var _c63: FightReading
var _c64: FightScreen
var _c65: FightSkills
var _c66: FightStage2D
var _c67: FightStudy
var _c68: FightTells
var _c69: FightView3D
var _c70: FightWeek
var _c71: Fighter
var _c72: FighterGenerator
var _c73: FighterStage
var _c74: FlagView
var _c75: Fmt
var _c76: Fonts
var _c77: Fortuna
var _c78: GameEmblem
var _c79: GameWorld
var _c80: GenReal
var _c81: GymLogo
var _c82: GymLogoArt
var _c83: GymView
var _c84: HairShape
var _c85: Health
var _c86: HeatBar
var _c87: History
var _c88: Hype
var _c89: I18n
var _c90: IdentityGen
var _c91: Inbox
var _c92: InboxKit
var _c93: InkArt
var _c94: InkStudio
var _c95: IntroOverlay
var _c96: KitGeom
var _c97: KitPattern
var _c98: LeaguePast
var _c99: Leagues
var _c100: Legacy
var _c101: MatchIdeas
var _c102: MatchKit
var _c103: Matchmaker
var _c104: Moment
var _c105: Morale
var _c106: NameGenerator
var _c107: Negotiation
var _c108: Noticiario
var _c109: OfferRead
var _c110: Org
var _c111: OrgBadge
var _c112: OrgEmblems
var _c113: OrgKit
var _c114: OrgLook
var _c115: OrgMarks
var _c116: PastFights
var _c117: PatternTranslation
var _c118: PerfPanel
var _c119: PeriodSheet
var _c120: Persona
var _c121: PhotoLayers
var _c122: PhotoModel
var _c123: PlanEditor
var _c124: PlanSheet
var _c125: Portrait
var _c126: PortraitBake
var _c127: PortraitView
var _c128: Press
var _c129: PressKit
var _c130: PromoDeal
var _c131: PromoMarks
var _c132: Promotions
var _c133: Rankings
var _c134: RealBouts
var _c135: RealOrgs
var _c136: RealPhotoFetcher
var _c137: RealPhotos
var _c138: RealRep
var _c139: RealWorld
var _c140: Reality
var _c141: RealitySheet
var _c142: Repute
var _c143: Rig2D
var _c144: RigInk
var _c145: Ringside
var _c146: Rival
var _c147: RivalSheet
var _c148: Rivalry
var _c149: RngUtil
var _c150: RoleSwap
var _c151: RosterKit
var _c152: RosterLook
var _c153: Scenarios
var _c154: ScoreBars
var _c155: Scouting
var _c156: Season
var _c157: SeasonKit
var _c158: SessionHook
var _c159: Sfx
var _c160: Signature
var _c161: Signing
var _c162: Social
var _c163: Sparkline
var _c164: StaffMarket
var _c165: StaffRow
var _c166: StageFX
var _c167: StarsView
var _c168: Styles
var _c169: SubScenes
var _c170: SupportBar
var _c171: SwapSheet
var _c172: TVDeal
var _c173: TalkSheet
var _c174: Team
var _c175: TeamBadge
var _c176: Titles
var _c177: TopBar
var _c178: TouchScroll
var _c179: Trajetoria
var _c180: Tutorial
var _c181: TutorialKit
var _c182: TvGfx
var _c183: UIColors
var _c184: UIKit
var _c185: UILayout
var _c186: UITokens
var _c187: UfcSample
var _c188: UfcTv
var _c189: Venue
var _c190: Vida
var _c191: VisualIdentity
var _c192: Walkout
var _c193: Wardrobe
var _c194: WeekKit
var _c195: WeightPlan
var _c196: WorldGenerator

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
