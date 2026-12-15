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
var _c53: FaceShade
var _c54: Facilities
var _c55: Fame
var _c56: FightDamage
var _c57: FightEngine
var _c58: FightEvent
var _c59: FightHud
var _c60: FightJourney
var _c61: FightJudges
var _c62: FightKit
var _c63: FightPlan
var _c64: FightReading
var _c65: FightScreen
var _c66: FightSkills
var _c67: FightStage2D
var _c68: FightStudy
var _c69: FightTells
var _c70: FightView3D
var _c71: FightWeek
var _c72: Fighter
var _c73: FighterGenerator
var _c74: FighterStage
var _c75: FlagView
var _c76: Fmt
var _c77: Fonts
var _c78: Fortuna
var _c79: GameEmblem
var _c80: GameWorld
var _c81: GenReal
var _c82: GymLogo
var _c83: GymLogoArt
var _c84: GymView
var _c85: HairShape
var _c86: Health
var _c87: HeatBar
var _c88: History
var _c89: Hype
var _c90: I18n
var _c91: IdentityGen
var _c92: Inbox
var _c93: InboxKit
var _c94: InkArt
var _c95: InkStudio
var _c96: IntroOverlay
var _c97: KitGeom
var _c98: KitPattern
var _c99: LeaguePast
var _c100: Leagues
var _c101: Legacy
var _c102: MatchIdeas
var _c103: MatchKit
var _c104: Matchmaker
var _c105: Moment
var _c106: Morale
var _c107: NameGenerator
var _c108: Negotiation
var _c109: Noticiario
var _c110: OfferRead
var _c111: Org
var _c112: OrgBadge
var _c113: OrgEmblems
var _c114: OrgKit
var _c115: OrgLook
var _c116: OrgMarks
var _c117: PastFights
var _c118: PatternTranslation
var _c119: PerfPanel
var _c120: PeriodSheet
var _c121: Persona
var _c122: PhotoLayers
var _c123: PhotoModel
var _c124: PlanEditor
var _c125: PlanSheet
var _c126: Portrait
var _c127: PortraitBake
var _c128: PortraitView
var _c129: Press
var _c130: PressKit
var _c131: PromoDeal
var _c132: PromoMarks
var _c133: Promotions
var _c134: Rankings
var _c135: RealBouts
var _c136: RealOrgs
var _c137: RealPhotoFetcher
var _c138: RealPhotos
var _c139: RealRep
var _c140: RealWorld
var _c141: Reality
var _c142: RealitySheet
var _c143: Repute
var _c144: Rig2D
var _c145: RigInk
var _c146: Ringside
var _c147: Rival
var _c148: RivalSheet
var _c149: Rivalry
var _c150: RngUtil
var _c151: RoleSwap
var _c152: RosterKit
var _c153: RosterLook
var _c154: Scenarios
var _c155: ScoreBars
var _c156: Scouting
var _c157: Season
var _c158: SeasonKit
var _c159: SessionHook
var _c160: Sfx
var _c161: Signature
var _c162: Signing
var _c163: SlantButton
var _c164: Social
var _c165: Sparkline
var _c166: StaffMarket
var _c167: StaffRow
var _c168: StageFX
var _c169: StarsView
var _c170: Styles
var _c171: SubScenes
var _c172: SupportBar
var _c173: SwapSheet
var _c174: TVDeal
var _c175: TalkSheet
var _c176: Team
var _c177: TeamBadge
var _c178: Titles
var _c179: TopBar
var _c180: TouchScroll
var _c181: Trajetoria
var _c182: Tutorial
var _c183: TutorialKit
var _c184: TvGfx
var _c185: UIColors
var _c186: UIKit
var _c187: UILayout
var _c188: UITokens
var _c189: UfcSample
var _c190: UfcTv
var _c191: Venue
var _c192: Vida
var _c193: VisualIdentity
var _c194: Walkout
var _c195: Wardrobe
var _c196: WeekKit
var _c197: WeightPlan
var _c198: WorldGenerator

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
