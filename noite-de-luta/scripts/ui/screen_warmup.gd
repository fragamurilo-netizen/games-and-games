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
var _c65: FightStudy
var _c66: FightTells
var _c67: FightView3D
var _c68: FightWeek
var _c69: Fighter
var _c70: FighterGenerator
var _c71: FighterStage
var _c72: FlagView
var _c73: Fmt
var _c74: Fonts
var _c75: Fortuna
var _c76: GameEmblem
var _c77: GameWorld
var _c78: GenReal
var _c79: GymLogo
var _c80: GymLogoArt
var _c81: GymView
var _c82: HairShape
var _c83: Health
var _c84: HeatBar
var _c85: History
var _c86: Hype
var _c87: I18n
var _c88: IdentityGen
var _c89: Inbox
var _c90: InboxKit
var _c91: InkArt
var _c92: InkStudio
var _c93: IntroOverlay
var _c94: KitGeom
var _c95: KitPattern
var _c96: LeaguePast
var _c97: Leagues
var _c98: Legacy
var _c99: Matchmaker
var _c100: Moment
var _c101: Morale
var _c102: NameGenerator
var _c103: Negotiation
var _c104: Noticiario
var _c105: OfferRead
var _c106: Org
var _c107: OrgBadge
var _c108: OrgEmblems
var _c109: OrgKit
var _c110: OrgLook
var _c111: OrgMarks
var _c112: PastFights
var _c113: PatternTranslation
var _c114: PerfPanel
var _c115: PeriodSheet
var _c116: Persona
var _c117: PlanEditor
var _c118: PlanSheet
var _c119: Portrait
var _c120: PortraitBake
var _c121: PortraitView
var _c122: Press
var _c123: PressKit
var _c124: PromoDeal
var _c125: PromoMarks
var _c126: Promotions
var _c127: Rankings
var _c128: RealPhotoFetcher
var _c129: RealPhotos
var _c130: RealRep
var _c131: RealWorld
var _c132: Reality
var _c133: RealitySheet
var _c134: Repute
var _c135: Rig2D
var _c136: RigInk
var _c137: Ringside
var _c138: Rival
var _c139: RivalSheet
var _c140: Rivalry
var _c141: RngUtil
var _c142: RoleSwap
var _c143: RosterKit
var _c144: RosterLook
var _c145: Scenarios
var _c146: ScoreBars
var _c147: Scouting
var _c148: Season
var _c149: SeasonKit
var _c150: SessionHook
var _c151: Sfx
var _c152: Signature
var _c153: Signing
var _c154: Social
var _c155: Sparkline
var _c156: StaffMarket
var _c157: StaffRow
var _c158: StageFX
var _c159: StarsView
var _c160: Styles
var _c161: SubScenes
var _c162: SupportBar
var _c163: SwapSheet
var _c164: TVDeal
var _c165: TalkSheet
var _c166: Team
var _c167: TeamBadge
var _c168: Titles
var _c169: TopBar
var _c170: TouchScroll
var _c171: Trajetoria
var _c172: Tutorial
var _c173: TutorialKit
var _c174: TvGfx
var _c175: UIColors
var _c176: UIKit
var _c177: UILayout
var _c178: UITokens
var _c179: UfcSample
var _c180: UfcTv
var _c181: Venue
var _c182: Vida
var _c183: VisualIdentity
var _c184: Walkout
var _c185: Wardrobe
var _c186: WeekKit
var _c187: WeightPlan
var _c188: WorldGenerator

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
