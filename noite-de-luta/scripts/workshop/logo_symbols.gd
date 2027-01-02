class_name LogoSymbols
extends RefCounted
## Os símbolos que um logo pode usar, de todas as coleções do jogo, mais os de luta e os bichos desenhados aqui no
## formato de GymLogoArt ("sym" = só a metade esquerda; "sil" a silhueta; "layers" [tom, caminho, largura]).
##
## O nome guardado diz de onde o símbolo vem: sem prefixo, GymLogoArt ou DRAWN; "m:" as marcas de liga (PromoMarks);
## "t:" as tatuagens; "f:" as formas chapadas (KitArt). Nome novo só se acrescenta: as criações guardam o texto.
##
## Tudo inventado: nenhum emblema de academia, de liga ou de time de verdade.

const DRAWN := {
	"mao": {"sym": false,
		"sil": "M17 36C17 25 26 20 33 25C35 15 46 14 49 21C53 13 64 14 67 22C74 18 84 24 83 36L85 58C85 71 78 79 73 83V97H30V84C19 78 13 68 14 56Z",
		"layers": [["m", "M17 36C17 25 26 20 33 25C35 15 46 14 49 21C53 13 64 14 67 22C74 18 84 24 83 36L85 58C85 71 78 79 73 83V97H30V84C19 78 13 68 14 56Z"],
			["light", "M20 34C21 28 27 26 31 29V39H19ZM36 26C37 20 45 20 47 26V37H36ZM52 26C54 20 62 20 64 27V38H52ZM69 28C74 25 80 29 80 36V40H69Z"],
			["shade", "M85 58C85 71 78 79 73 83H30C50 80 66 76 72 60L80 46L84 46Z"],
			["ink", "M33 27V47M49 23V47M67 24V48", 2.8],
			["ink", "M15 56C15 48 22 46 30 47L55 49C66 50 69 58 64 64C61 68 55 69 49 68L28 70", 3.0],
			["deep", "M30 84H73V97H30Z"], ["acc", "M30 87.5H73V93H30Z"]]},
	"gorila": {"sym": true,
		"sil": "M50 5C39 3 30 8 26 18C17 22 13 31 15 41C8 43 6 53 11 59C13 62 17 63 20 62C20 78 31 94 50 96Z",
		"layers": [["m", "M50 5C39 3 30 8 26 18C17 22 13 31 15 41C8 43 6 53 11 59C13 62 17 63 20 62C20 78 31 94 50 96Z"],
			["shade", "M15 41C8 43 6 53 11 59C13 62 17 63 20 62C20 78 31 94 50 96V90C36 88 27 76 25 62C22 52 20 44 22 32C18 34 15 37 15 41Z"],
			["light", "M50 34C41 31 31 33 26 39C24 46 25 55 28 62C30 78 38 88 50 89Z"],
			["mid", "M50 56C41 54 33 58 32 67C32 78 40 86 50 87Z"],
			["ink", "M23 38C32 32 43 35 50 42V49C42 43 33 42 25 46Z"],
			["acc", "M30 47C34 45.5 39.5 47 43 51C39 54 33 53 30 47Z"], ["ink", "M37 47.6A2.3 2.3 0 1 1 37 52.4A2.3 2.3 0 1 1 37 47.6Z"],
			["ink", "M50 62C46 57 39 58 37 63C37 68 43 70 50 69Z"], ["ink", "M50 79C43 79 37 77 33 73", 2.2],
			["light", "M50 10C43 9 37 13 35 21C41 19 46 21 50 24Z"]]},
	"carneiro": {"sym": true,
		"sil": "M50 17C42 10 27 10 16 19C4 30 1 47 8 61C14 72 27 75 34 67L37 81C40 91 46 96 50 97Z",
		"layers": [["light", "M47 19C36 12 23 15 14 25C5 37 7 54 15 62C24 69 35 62 33 51C31 43 22 43 20 50C19 42 24 35 32 34C38 34 44 30 47 19Z"],
			["shade", "M14 25C5 37 7 54 15 62C24 69 35 62 33 51C31 58 24 60 18 54C11 46 10 35 14 25Z"],
			["ink", "M41 15L37 31M31 13L31 32M21 17L26 35M12 27L22 40M8 41L20 46M9 55L19 51M19 64L23 55", 1.8],
			["m", "M50 22C42 22 37 29 35 39C34 55 38 78 43 88C45 92 48 94 50 94Z"],
			["shade", "M35 39C34 55 38 78 43 88C45 92 48 94 50 94V88C45 84 42 74 41 60Z"],
			["ink", "M36 45C40 44 45 47 47 51L45 55C41 53 38 51 36 50Z"], ["acc", "M38.5 47.5C41 47.5 43.5 49 45 51.5C42 52.5 40 51 38.5 47.5Z"],
			["ink", "M50 78C46 76 43 77 42.5 80C44 84 47 86 50 86Z"]]},
	"javali": {"sym": true,
		"sil": "M50 13C42 11 36 13 30 18L16 5C12 17 14 28 19 34C13 44 13 55 18 63L10 58C8 72 15 83 27 85C33 93 42 97 50 97Z",
		"layers": [["m", "M50 13C42 11 36 13 30 18L16 5C12 17 14 28 19 34C13 44 13 55 18 63C18 76 30 94 50 97Z"],
			["deep", "M28 20L17.5 10C15.5 19 17.5 27 21 32Z"], ["shade", "M19 34C13 44 13 55 18 63C20 76 32 92 50 95V90C34 84 25 68 25 48Z"],
			["light", "M50 62C40 59 32 65 32 75C34 86 42 91 50 91Z"], ["ink", "M43 70C38 71 37 80 41 83C46 82 47 73 43 70Z"],
			["white", "M32 85C20 86 11 77 11 62C17 71 25 74 33 73Z"], ["ink", "M22 42C30 40 39 44 45 51L43 55C36 51 29 48 23 48Z"],
			["acc", "M28 48C32 47.5 37 49.5 40 52.5C36 55 31 53 28 48Z"], ["light", "M50 16C46 22 44 32 46 44L50 48Z"]]},
	"morcego": {"sym": true,
		"sil": "M50 36L45 20L41 32C38 30 36 30 33 30C27 19 14 16 1 22C10 29 13 40 11 55C17 48 23 48 28 55C33 50 38 54 41 63C45 64 48 72 50 84Z",
		"layers": [["m", "M50 36L45 20L41 32C38 30 36 30 33 30C27 19 14 16 1 22C10 29 13 40 11 55C17 48 23 48 28 55C33 50 38 54 41 63C45 64 48 72 50 84Z"],
			["shade", "M33 30C34 38 32 47 28 55C33 50 38 54 41 63C45 64 48 72 50 84V58C44 54 38 44 33 30Z"],
			["ink", "M33 30C28 36 18 42 12 50M33 30C33 40 31 48 28.5 54", 1.5], ["acc", "M43.5 40L49 43V46C46 46 44 44 43.5 40Z"]]},
	"aranha": {"sym": true,
		"sil": "M50 24C40 24 37 33 41 41L20 25L8 35L5 31L20 16L42 34L41 41C37 43 34 46 32 49L13 46L4 60L0 57L10 39L36 44C31 50 30 56 31 60L14 65L9 82L4 80L9 60L30 54C29 62 31 68 33 72L21 82L21 98L15 98L15 78L32 65C35 79 43 88 50 89Z",
		"layers": [["m", "M50 24C40 24 37 33 41 41L20 25L8 35L5 31L20 16L42 34L41 41C37 43 34 46 32 49L13 46L4 60L0 57L10 39L36 44C31 50 30 56 31 60L14 65L9 82L4 80L9 60L30 54C29 62 31 68 33 72L21 82L21 98L15 98L15 78L32 65C35 79 43 88 50 89Z"],
			["acc", "M50 56L42 50V54L48 62L42 72V76L50 68Z"], ["white", "M44.5 30.5A2 2 0 1 1 44.5 34.5A2 2 0 1 1 44.5 30.5Z"], ["light", "M37 52C34 60 36 70 41 77C38 68 38 60 40 53Z"]]},
	"ninja": {"sym": true,
		"sil": "M50 4C27 4 14 21 14 46C14 72 29 93 50 97Z",
		"layers": [["m", "M50 4C27 4 14 21 14 46C14 72 29 93 50 97Z"], ["shade", "M14 46C14 72 29 93 50 97V86C34 82 23 66 21 46Z"],
			["white", "M50 40C39 37 27 37 19 41C19 48 21 53 23 57C34 60 43 59 50 57Z"],
			["ink", "M25 43C33 41 41 44 47 49L46 52C40 49 32 47 26 47Z"], ["ink", "M33 48.2C37 48 41 50 43 52.4C39 55 35 53.6 33 48.2Z"],
			["acc", "M50 23C37 22 25 25 17 30L15 38C27 33 39 32 50 33Z"], ["light", "M50 8C43 8 37 11 33 16C39 14 45 14 50 15Z"],
			["ink", "M50 68C40 68 31 66 25 62M50 79C42 79 35 77 30 73", 1.6]]},
	"viking": {"sym": true,
		"sil": "M50 11C37 11 28 18 24 31C15 31 9 24 7 7C-2 23 1 43 18 49C18 55 18 59 19 63H25C26 79 37 92 50 98Z",
		"layers": [["light", "M23 34C14 33 8.5 26 7 13C1 27 5 41 19 46Z"], ["shade", "M23 34C14 33 9 28 7.5 20C7 31 12 39 20 42Z"],
			["m", "M50 13C38 13 29 20 25 33L19 49V55H50Z"], ["shade", "M25 33L19 49V55H28C28 44 30 34 36 24C31 26 27 29 25 33Z"],
			["ink", "M19 46H50V56H45L42 52H26L24 58H19Z"], ["white", "M26 53H43C43 58 37 60 33 60C29 60 26 58 26 53Z"], ["ink", "M36 53.5A2.4 2.4 0 1 1 36 58.4A2.4 2.4 0 1 1 36 53.5Z"],
			["light", "M50 20C47 20 46 24 46 30V66L50 70Z"], ["acc", "M25 60C31 66 40 67 50 70V97C38 91 27 79 25 60Z"],
			["ink", "M50 76C45 76 41 74 38 73M34 70C34 77 37 83 41 87M43 78C43 84 45 88 48 92", 1.6]]},
	"caveira": {"sym": true,
		"sil": "M50 4C25 4 9 21 9 44C9 56 14 63 20 67C22 70 21 74 21 79L31 82V95H50Z",
		"layers": [["m", "M50 4C25 4 9 21 9 44C9 56 14 63 20 67C22 70 21 74 21 79L31 82V95H50Z"],
			["shade", "M9 44C9 56 14 63 20 67C22 70 21 74 21 79L31 82V95H50V90H37V77L27 73C28 66 24 62 20 58C15 53 14 46 15 36C11 38 9 41 9 44Z"],
			["ink", "M18 47C20 37 39 36 43 45C45 55 39 64 30 64C21 64 16 56 18 47Z"], ["acc", "M29 48A4 4 0 1 1 29 56A4 4 0 1 1 29 48Z"],
			["ink", "M50 56C46 60 43 67 45 71L50 69Z"], ["ink", "M37 80V94M44 80V94M50 80V94", 2.2], ["light", "M50 9C40 9 31 13 26 20C34 16 42 15 50 16Z"]]},
	"presas": {"sym": true,
		"sil": "M50 24C34 14 15 16 1 29C8 62 27 82 50 86Z",
		"layers": [["m", "M50 24C34 14 15 16 1 29C8 62 27 82 50 86Z"], ["ink", "M50 33C36 25 21 26 10 33C17 57 32 73 50 76Z"],
			["white", "M50 34C37 26 22 27 11 34L16 41L21 36L26 57L32 38L37 45L42 39L46 45L50 41Z"],
			["white", "M50 74C42 73 35 69 30 65L32 57L36 63L39 55L43 65L46 60L50 65Z"], ["light", "M46 24C34 18 20 19 8 27C22 22 34 23 46 28Z"]]},
	"punhos": {"sym": false,
		"sil": "M56.2 79.1L59 68.9C56 65.9 54.7 62.3 54.7 58.4C49.3 55.9 48.1 50.1 51.4 46C53.9 42.8 57.8 42.8 60.6 44.6C63.5 35.5 71.6 32.2 80.3 34.5C91 37.4 96.3 46.5 92.7 57.6C90 65.7 85.2 71.5 80.5 74.6L75.7 92.6ZM43.8 79.1L41 68.9C44 65.9 45.3 62.3 45.3 58.4C50.7 55.9 51.9 50.1 48.6 46C46.1 42.8 42.2 42.8 39.4 44.6C36.5 35.5 28.4 32.2 19.7 34.5C9 37.4 3.7 46.5 7.3 57.6C10 65.7 14.8 71.5 19.5 74.6L24.3 92.6Z",
		"layers": [["m", "M58.7 69.9L59 68.9C56 65.9 54.7 62.3 54.7 58.4C49.3 55.9 48.1 50.1 51.4 46C53.9 42.8 57.8 42.8 60.6 44.6C63.5 35.5 71.6 32.2 80.3 34.5C91 37.4 96.3 46.5 92.7 57.6C90 65.7 85.2 71.5 80.5 74.6L80.2 75.7Z"], ["shade", "M91.3 42.4C93.9 47 94.2 52 92.7 57.6C90 65.7 85.2 71.5 80.5 74.6L71.8 72.3C81.5 68.9 88.9 57.7 91.3 42.4Z"], ["light", "M65.9 43.3C69 37.6 74 35.6 79.6 37.1C74.8 38.5 71.3 41.4 68.7 46.8Z"],
			["ink", "M60.6 44.6C64.8 47.4 66.2 52.2 64.3 57.1C62.3 60.5 58.5 60.5 54.7 58.4", 3.0], ["acc", "M59 68.9L80.5 74.6L75.7 92.6L54.2 86.8Z"], ["deep", "M59 68.9L80.5 74.6L79.7 77.7L58.2 72Z"],
			["ink", "M63.1 76L72.1 83.4M73.4 78.8L61.9 80.6M61.6 81.7L70.7 88.5M71.8 84.4L60.5 85.7", 2.0], ["m", "M41.3 69.9L41 68.9C44 65.9 45.3 62.3 45.3 58.4C50.7 55.9 51.9 50.1 48.6 46C46.1 42.8 42.2 42.8 39.4 44.6C36.5 35.5 28.4 32.2 19.7 34.5C9 37.4 3.7 46.5 7.3 57.6C10 65.7 14.8 71.5 19.5 74.6L19.8 75.7Z"], ["shade", "M8.7 42.4C6.1 47 5.8 52 7.3 57.6C10 65.7 14.8 71.5 19.5 74.6L28.2 72.3C18.5 68.9 11.1 57.7 8.7 42.4Z"],
			["light", "M34.1 43.3C31 37.6 26 35.6 20.4 37.1C25.2 38.5 28.7 41.4 31.3 46.8Z"], ["ink", "M39.4 44.6C35.2 47.4 33.8 52.2 35.7 57.1C37.7 60.5 41.5 60.5 45.3 58.4", 3.0], ["acc", "M41 68.9L19.5 74.6L24.3 92.6L45.8 86.8Z"],
			["deep", "M41 68.9L19.5 74.6L20.3 77.7L41.8 72Z"], ["ink", "M36.9 76L27.9 83.4M26.6 78.8L38.1 80.6M38.4 81.7L29.3 88.5M28.2 84.4L39.5 85.7", 2.0]]},
	"luva": {"sym": false,
		"sil": "M33 97V77C26 73 22 67 20 60C9 58 4 48 8 39C11 32 18 30 24 32C25 14 38 4 55 4C76 4 90 18 89 40C88 56 82 69 75 77V97Z",
		"layers": [["m", "M33 97V77C26 73 22 67 20 60C9 58 4 48 8 39C11 32 18 30 24 32C25 14 38 4 55 4C76 4 90 18 89 40C88 56 82 69 75 77V97Z"],
			["shade", "M79 13C86 20 89 29 89 40C88 56 82 69 75 77H58C74 66 82 42 79 13Z"], ["light", "M31 27C34 15 43 9 55 9C46 14 40 21 38 32ZM12 41C15 36 20 36 24 39C19 40 16 43 15 48Z"],
			["ink", "M24 32C33 35 38 43 37 53C35 60 28 62 20 60", 3.0], ["ink", "M46 60C54 63 64 62 71 57", 2.6], ["deep", "M33 77H75V97H33Z"], ["acc", "M33 77H75V83H33Z"], ["acc", "M46 86L62 95M62 86L46 95", 2.6]]},
	"sino": {"sym": true,
		"sil": "M50 5C45 5 43 9 43 14C28 18 21 31 21 50C21 64 17 71 8 77V84H50ZM38 86H50V98C43 98 38 93 38 86Z",
		"layers": [["m", "M50 5C45 5 43 9 43 14C28 18 21 31 21 50C21 64 17 71 8 77V84H50Z"], ["shade", "M28 30C22 38 21 46 21 50C21 64 17 71 8 77V84H24C32 74 30 48 34 26Z"],
			["light", "M50 18C43 20 39 30 39 46V60L44 62C44 40 45 28 50 24Z"], ["ink", "M9 76.5H50M20 66H50", 2.2], ["acc", "M38 86H50V98C43 98 38 93 38 86Z"]]},
	"ringue": {"sym": true,
		"sil": "M6 14H20V28H50V36H20V46H50V54H20V64H50V72H20V82H50V96H2V82H6Z",
		"layers": [["m", "M6 14H20V82H6Z"], ["light", "M20 28H50V36H20Z"], ["acc", "M20 46H50V54H20Z"], ["light", "M20 64H50V72H20Z"], ["shade", "M2 82H50V96H2Z"], ["deep", "M6 14H11V82H6Z"], ["ink", "M2 89H50", 2.0]]},
	"faixa_preta": {"sym": false,
		"sil": "M3 32H38C43 25 57 25 62 32H97V50H65L85 88L70 96L50 60L30 96L15 88L35 50H3Z",
		"layers": [["m", "M3 32H97V50H3Z"], ["m", "M35 50L15 88L30 96L50 60L70 96L85 88L65 50Z"], ["light", "M38 32C43 25 57 25 62 32L65 50C58 58 42 58 35 50Z"],
			["shade", "M3 44H35L33 50H3ZM97 44H65L67 50H97ZM50 60L56 56L74 94L70 96Z"], ["acc", "M25 69L40 77L36 85L20.5 77.5ZM75 69L60 77L64 85L79.5 77.5Z"], ["ink", "M38 32C41 40 59 40 62 32M44 54L46 38M56 54L54 38", 2.0]]},
	"haltere": {"sym": true,
		"sil": "M1 41H7V31H13V22H25V42H50V58H25V78H13V69H7V59H1Z",
		"layers": [["m", "M13 22H25V78H13Z"], ["mid", "M7 31H13V69H7Z"], ["shade", "M1 41H7V59H1ZM21 22H25V78H21Z"], ["light", "M25 42H50V47H25ZM15 25H18V75H15Z"], ["mid", "M25 47H50V58H25Z"], ["ink", "M32 42V58M38 42V58M44 42V58M50 42V58", 1.6]]},
	"peso": {"sym": true,
		"sil": "M50 5C32 5 24 16 27 31L31 43C18 51 12 65 16 79C19 89 26 96 34 96H50V39L40 38L38 28C37 22 42 18 50 18Z",
		"layers": [["m", "M31 43C18 51 12 65 16 79C19 89 26 96 34 96H50V39Z"], ["mid", "M50 5C32 5 24 16 27 31L31 43L41 40L38 28C37 22 42 18 50 18Z"],
			["shade", "M31 43C18 51 12 65 16 79C19 89 26 96 34 96H50V90C30 90 22 74 27 56Z"], ["light", "M50 8C38 8 31 14 31 24C35 15 42 13 50 13Z"], ["acc", "M50 56A14 14 0 0 0 50 84Z"]]},
	"trofeu": {"sym": true,
		"sil": "M50 5H24V13H8C8 32 16 43 29 46C33 54 39 58 44 60V74H33V83H25V95H50Z",
		"layers": [["m", "M50 5H24V13C24 36 32 56 50 62Z"], ["shade", "M24 13H8C8 32 16 43 29 46L26 37C19 35 15 28 15 20H24ZM24 5H30C30 30 36 50 50 58V62C32 56 24 36 24 5Z"],
			["mid", "M44 60H50V74H44Z"], ["deep", "M25 83H50V95H25Z"], ["m", "M33 74H50V83H33Z"], ["acc", "M50 18L46.5 27L37 27.5L44.5 33.5L42 43L50 37.5Z"], ["light", "M34 9H39C39 26 41 38 46 48C38 40 34 26 34 9Z"]]},
	"martelo": {"sym": false,
		"sil": "M14 10H62C76 10 86 17 94 30L88 38C80 34 72 36 66 42H58V97H40V42H14Z",
		"layers": [["light", "M14 10H62C76 10 86 17 94 30L88 38C80 34 72 36 66 42H14Z"], ["mid", "M14 28H66C74 24 84 26 91 34L88 38C80 34 72 36 66 42H14Z"], ["shade", "M14 10H24V42H14Z"], ["m", "M40 42H58V97H40Z"], ["shade", "M52 42H58V97H52Z"], ["ink", "M40 56H58M40 64H58M40 72H58M40 80H58", 1.8]]},
	"torii": {"sym": true,
		"sil": "M50 16C33 16 17 14 1 8L6 27L14 29L13 42H8V53H13L10 95H23L25 53H50V42H26L27 30H50Z",
		"layers": [["deep", "M50 16C33 16 17 14 1 8L4 18C18 23 34 24 50 24Z"], ["m", "M4 18C18 23 34 24 50 24V30C36 30 20 30 6 27Z"], ["m", "M14 29L10 95H23L27 30Z"], ["m", "M8 42H50V53H8Z"],
			["shade", "M20 30L16 95H23L27 30ZM8 50H50V53H8Z"], ["acc", "M45 30H50V42H45Z"], ["ink", "M10 88H23.4", 4.0]]},
	"ancora": {"sym": true,
		"sil": "M50 2C41 2 36 8 36 16C36 22 40 26 44 28V36H27V47H44V82C31 79 22 72 20 61L29 65L14 42L2 68L11 64C15 84 31 96 50 98Z",
		"layers": [["m", "M50 2C41 2 36 8 36 16C36 22 40 26 44 28V36H27V47H44V82C31 79 22 72 20 61L29 65L14 42L2 68L11 64C15 84 31 96 50 98Z"],
			["ink", "M50 10A6 6 0 0 0 50 22Z"], ["shade", "M11 64C15 84 31 96 50 98V90C32 88 20 78 16 62ZM27 43H44V47H27Z"], ["light", "M47 30H50V82L47 81Z"]]},
	"olho": {"sym": true,
		"sil": "M50 20C28 20 12 32 1 50C12 68 28 80 50 80Z",
		"layers": [["m", "M50 20C28 20 12 32 1 50C12 68 28 80 50 80Z"], ["white", "M50 31C34 31 21 38 12 50C21 62 34 69 50 69Z"], ["acc", "M50 31A19 19 0 0 0 50 69Z"], ["ink", "M50 41A9 9 0 0 0 50 59Z"], ["white", "M44 42A3.4 3.4 0 1 1 44 48.8A3.4 3.4 0 1 1 44 42Z"], ["ink", "M50 31C34 31 21 38 12 50", 3.0]]},
}

const DRAWN_NAMES := {"mao": "Punho fechado", "gorila": "Gorila", "carneiro": "Carneiro", "javali": "Javali", "morcego": "Morcego", "aranha": "Aranha", "ninja": "Ninja", "viking": "Viking",
	"caveira": "Caveira", "presas": "Presas", "punhos": "Punhos", "luva": "Luva", "sino": "Sino", "ringue": "Ringue", "faixa_preta": "Faixa preta", "haltere": "Haltere", "peso": "Peso russo",
	"trofeu": "Troféu", "martelo": "Martelo", "torii": "Portal", "ancora": "Âncora", "olho": "Olho"}
const MARK_NAMES := {"folhas": "Folhas", "chapeu": "Chapéu", "predios": "Prédios", "cuia": "Cuia", "chevron": "Divisa", "malha": "Alambrado", "cacto": "Cacto", "estrela": "Estrela", "coroa": "Coroa",
	"colmeia": "Colmeia", "trevo": "Trevo", "asa": "Asa", "raio": "Raio", "grade": "Grade", "garras": "Garras", "montanhas": "Montanhas", "bigorna": "Bigorna", "hexagono": "Hexágono", "torres": "Torres",
	"sol_disco": "Sol", "brilho": "Brilho", "luz": "Luz", "muralha": "Muralha", "pagode": "Pagode", "piramide": "Pirâmide", "bussola": "Bússola", "pinheiros": "Pinheiros", "arvore": "Árvore",
	"shanyrak": "Cúpula", "chifres": "Chifres", "sabres": "Sabres", "zigue": "Zigue-zague", "planalto": "Planalto", "inti": "Sol com rosto", "delta": "Delta", "machado": "Machado", "falcao": "Falcão",
	"tigre": "Listras de tigre", "boleadeira": "Boleadeira", "lua": "Lua", "arena": "Arena", "cinturao": "Cinturão", "louros": "Louros"}
## Coleções na ordem da grade, com o nome do filtro.
const BEASTS := ["lobo", "leao", "aguia", "cobra", "touro", "urso", "tubarao", "escorpiao", "felino", "tigre", "bulldog", "dragao", "fenix", "coruja", "rino", "corvo", "louva", "vespa", "cavalo", "bisao"]
const DRAWN_BEASTS := ["gorila", "carneiro", "javali", "morcego", "aranha"]

## Tatuagens que são faixa ou paisagem: num logo viram borrão.
const LOOSE := ["eagle", "wings", "waves", "tide", "barbed", "honeycomb", "scales", "meander", "red_bolt", "pulse", "lotus", "peony", "sakura", "bamboo", "mountain", "sierra", "eclipse", "sunburst"]

static var _options: Array = []


## [[nome guardado, nome na tela, família], ...]
static func options() -> Array:
	if _options.is_empty():
		for k: String in BEASTS:
			_options.append([k, GymLogo.ICON_NAMES[k], "Bichos"])
		for k: String in DRAWN_BEASTS:
			_options.append([k, DRAWN_NAMES[k], "Bichos"])
		for k: String in DRAWN:
			if k not in DRAWN_BEASTS:
				_options.append([k, DRAWN_NAMES[k], "Luta"])
		for k: String in GymLogo.ICONS:
			if k not in BEASTS:
				_options.append([k, GymLogo.ICON_NAMES[k], "Luta"])
		for k: String in PromoMarks.MOTIFS:
			_options.append(["m:" + k, MARK_NAMES[k], "Marcas"])
		for k: String in KitArt.MOTIFS:
			if k not in LOOSE:
				_options.append(["t:" + k, InkStudio.NAMES[k], "Tatuagem"])
		for k: String in KitArt.SHAPES:
			_options.append(["f:" + k, KitArt.SHAPES[k][0], "Formas"])
	return _options


static func drawing(k: String) -> Dictionary:
	return DRAWN.get(k, GymLogoArt.ICON_DEF.get(k, {}))


## O símbolo em volta de (0, 0), com `side` de lado. `style`: "cores" (com volume), "chapado" (uma cor e os vãos) ou
## "contorno" (chapado com um traço em volta). `pal`: GymLogo.palette; `gap`: a cor dos vãos; `edge`: a do traço.
static func svg(name: String, style: String, side: float, pal: Dictionary, gap: String, edge: String, uid: String) -> String:
	var ink := "#" + (pal.m as Color).to_html(false)
	var thick := 7.0 if style == "contorno" else 0.0
	if name.begins_with("t:"):
		var l := {"motivo": name.substr(2), "cor": ink, "cor2": gap}
		var art := KitArt._motif(l, side * 1.06)
		return (_ringed(art, edge, thick * 1.9) if thick > 0.0 else "") + art
	if name.begins_with("f:"):
		var key := name.substr(2)
		var l := {"cor": ink, "cor2": edge, "borda": 0.6 if thick > 0.0 else 0.0}
		return KitArt._inked(l, KitArt.splash(7, 50.0) if key == "respingo" else String(KitArt.SHAPES[key][1]), side / 100.0, 'fill-rule="evenodd"')
	if name.begins_with("m:"):
		var k := side / 100.0
		var acc := "#" + (pal.gold as Color).to_html(false) if style == "cores" else ink
		var art := PromoMarks._motif(name.substr(2), ink, gap, acc)
		var halo := ""
		if style != "chapado":
			var around := "#" + (pal.ink as Color).to_html(false) if style == "cores" else edge
			halo = '<g stroke="%s" stroke-width="%.1f" stroke-linejoin="round" stroke-linecap="round">%s</g>' % [around, 6.0 if style == "cores" else thick * 1.3, PromoMarks._motif(name.substr(2), around, around, around)]
		return '<g transform="scale(%.4f) translate(-50 -50)">%s%s</g>' % [k, halo, art]
	var d := drawing(name)
	if d.is_empty():
		return ""
	if style == "cores":
		return _named(GymLogo.drawn_svg(d, uid, pal, 0.0, 0.0, side), uid)
	return _flat(d, side, ink, gap, edge, thick)


## Os degradês de um logo moram no mesmo arquivo: cada símbolo usa os seus nomes.
static func _named(art: String, uid: String) -> String:
	return art.replace("url(#gls)", "url(#gls%s)" % uid)


static func _ringed(art: String, edge: String, thick: float) -> String:
	var re := RegEx.create_from_string('fill="#[0-9a-fA-F]+"')
	return re.sub(art, 'fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"' % [edge, edge, thick], true)


static func _flat(d: Dictionary, side: float, ink: String, gap: String, edge: String, thick: float) -> String:
	var out := '<g transform="scale(%.4f) translate(-50 -50)">' % (side / 100.0)
	var halves := ["", ' transform="translate(100 0) scale(-1 1)"'] if bool(d.sym) else [""]
	if thick > 0.0:
		for hv: String in halves:
			out += '<g%s><path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/></g>' % [hv, d.sil, edge, edge, thick * 2.0]
	for hv: String in halves:
		# O fio da mesma cor fecha a emenda das duas metades.
		out += '<g%s><path d="%s" fill="%s" stroke="%s" stroke-width="0.7"/>' % [hv, d.sil, ink, ink]
		for part: Array in d.layers:
			if part[0] in ["ink", "deep", "shade"]:
				var dim := {"ink": 1.0, "deep": 0.62, "shade": 0.34}[part[0]] as float
				if part.size() > 2:
					out += '<path d="%s" fill="none" stroke="%s" stroke-opacity="%.2f" stroke-width="%.1f" stroke-linecap="round"/>' % [part[1], gap, dim, float(part[2]) * 1.3]
				else:
					out += '<path d="%s" fill="%s" fill-opacity="%.2f"/>' % [part[1], gap, dim]
		out += "</g>"
	return out + "</g>"
