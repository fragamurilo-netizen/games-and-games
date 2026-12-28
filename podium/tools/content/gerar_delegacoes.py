#!/usr/bin/env python3
"""Completa data/paises.json com todas as delegações, os bancos de nomes que faltavam, a tradição real de cada país por
prova (data/potencias.json) e o quadro histórico real de medalhas (data/quadro.json).

python3 tools/content/gerar_delegacoes.py PASTA_DO_FLAG_ICONS     (npm pack flag-icons; pasta com flags/4x3)
"""
import json, os, shutil, sys

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
# código|iso|nome|banco de nomes|cores do uniforme|origens|nível (0 a 5)|pontos fortes
T = """
ANG|ao|Angola|ao|#cc092f,#111111,#ffcb00|af1|1|handebol basquete
BEN|bj|Benin|wf|#fcd116,#008751,#e8112d|af1|0|
BUR|bf|Burkina Faso|wf|#ef2b2d,#009e49,#fcd116|af1|0|
BDI|bi|Burundi|rw|#ce1126,#1eb53a,#ffffff|af1|0|
CMR|cm|Camarões|wf|#007a5e,#ce1126,#fcd116|af1|1|futebol luta
CPV|cv|Cabo Verde|ao|#003893,#ffffff,#cf2027|af7 la3|0|boxe
CAF|cf|Rep. Centro-Africana|wf|#003082,#ffffff,#ffce00|af1|0|
CHA|td|Chade|sn|#002664,#fecb00,#c60c30|af1|0|
COM|km|Comores|sn|#3a75c4,#ffffff,#3d8e33|af7 me3|0|
CGO|cg|Congo|wf|#009543,#fbde4a,#dc241f|af1|0|
COD|cd|RD Congo|wf|#007fff,#f7d618,#ce1021|af1|0|
CIV|ci|Costa do Marfim|wf|#f77f00,#ffffff,#009e60|af1|1|atletismo taekwondo
DJI|dj|Djibuti|so|#6ab2e7,#12ad2b,#ffffff|et1|0|
GEQ|gq|Guiné Equatorial|ao|#3e9a00,#ffffff,#e32118|af1|0|
ERI|er|Eritreia|et|#4189dd,#ea0437,#12ad2b|et1|1|ciclismo
SWZ|sz|Essuatíni|za2|#3e5eb9,#ffd900,#b10c0c|af1|0|
GAB|ga|Gabão|wf|#3a75c4,#009e60,#fcd116|af1|0|
GAM|gm|Gâmbia|sn|#ce1126,#0c1c8c,#3a7728|af1|0|
GHA|gh|Gana|gh|#ffffff,#ce1126,#fcd116|af1|1|boxe futebol
GUI|gn|Guiné|sn|#ce1126,#fcd116,#009460|af1|0|
GBS|gw|Guiné-Bissau|ao|#ce1126,#fcd116,#009e49|af1|0|luta
LES|ls|Lesoto|za2|#00209f,#ffffff,#009543|af1|0|
LBR|lr|Libéria|gh|#002868,#ffffff,#bf0a30|af1|0|atletismo
LBA|ly|Líbia|ar1|#239e46,#e70013,#111111|me1|0|
MAD|mg|Madagascar|mg|#fc3d32,#007e3a,#ffffff|se5 af5|0|
MAW|mw|Malaui|za2|#ce1126,#111111,#339e35|af1|0|
MLI|ml|Mali|sn|#14b53a,#fcd116,#ce1126|af1|0|basquete
MTN|mr|Mauritânia|sn|#006233,#ffc400,#d01c1f|af6 me4|0|
MRI|mu|Ilhas Maurício|mu|#ea2839,#1a206d,#ffd500|sa7 af3|0|badminton
MOZ|mz|Moçambique|ao|#009639,#fcd116,#d21034|af1|0|
NAM|na|Namíbia|za|#003580,#d21034,#009543|af9 eu1|1|cricket
NIG|ne|Níger|sn|#e05206,#ffffff,#0db02b|af1|0|taekwondo
RWA|rw|Ruanda|rw|#00a1de,#fad201,#20603d|af1|0|ciclismo
STP|st|São Tomé e Príncipe|ao|#12ad2b,#ffce00,#d21034|af1|0|canoagem
SEN|sn|Senegal|sn|#ffffff,#00853f,#fdef42|af1|1|futebol luta basquete
SEY|sc|Seicheles|mu|#003f87,#d62828,#fcd856|af7 sa3|0|
SLE|sl|Serra Leoa|gh|#1eb53a,#ffffff,#0072c6|af1|0|
SOM|so|Somália|so|#4189dd,#ffffff,#1b4f91|et1|0|
SSD|ss|Sudão do Sul|ss|#111111,#da121a,#078930|af1|0|basquete
SUD|sd|Sudão|ar1|#d21034,#ffffff,#007229|af7 me3|0|
TAN|tz|Tanzânia|tz|#1eb53a,#00a3dd,#fcd116|af1|0|
TOG|tg|Togo|wf|#006a4e,#ffce00,#d21034|af1|0|
ZAM|zm|Zâmbia|za2|#198a00,#ef7d00,#111111|af1|0|futebol
ZIM|zw|Zimbábue|za2|#ffd200,#006400,#d40000|af9 eu1|1|cricket
ANT|ag|Antígua e Barbuda|jm|#111111,#0072c6,#fcd116|af1|0|cricket
ARU|aw|Aruba|nl2|#418fde,#ffd100,#da291c|la6 af4|0|
BAH|bs|Bahamas|jm|#00abc9,#fae042,#111111|af9 eu1|1|atletismo
BAR|bb|Barbados|jm|#00267f,#ffc726,#111111|af1|0|atletismo cricket
BIZ|bz|Belize|jm|#003f87,#ce1126,#ffffff|af5 la5|0|
BER|bm|Bermudas|gb|#cf142b,#ffffff,#00247d|af6 eu4|0|triatlo
BOL|bo|Bolívia|pe|#007934,#ffe000,#d52b1e|la1|0|
IVB|vg|Ilhas Virgens Britânicas|jm|#006129,#ffcc00,#00247d|af1|0|atletismo
CAY|ky|Ilhas Cayman|jm|#00247d,#cf142b,#ffffff|af6 eu4|0|
CRC|cr|Costa Rica|ce|#002b7f,#ffffff,#ce1126|la7 eu3|0|bmx surfe
DMA|dm|Dominica|jm|#006b3f,#fcd116,#111111|af1|0|atletismo
ESA|sv|El Salvador|ce|#0f47af,#ffffff,#6a8fd8|la1|0|surfe
GRN|gd|Granada|jm|#ce1126,#fcd116,#007a5e|af1|1|atletismo
GUA|gt|Guatemala|ce|#4997d0,#ffffff,#23527c|la1|0|tiro
GUY|gy|Guiana|jm|#009e49,#fcd116,#ce1126|sa5 af5|0|cricket
HAI|ht|Haiti|ht|#00209f,#d21034,#ffffff|af1|0|futebol
HON|hn|Honduras|ce|#00bce4,#ffffff,#0073cf|la1|0|futebol
NCA|ni|Nicarágua|ce|#0067c6,#ffffff,#3a8fd8|la1|0|beisebol
PAN|pa|Panamá|ce|#da121a,#072357,#ffffff|la6 af4|0|atletismo beisebol
PAR|py|Paraguai|py|#d52b1e,#ffffff,#0038a8|la1|0|remo
PER|pe|Peru|pe|#ffffff,#d91023,#8a0f1a|la1|1|surfe skate tiro
PUR|pr|Porto Rico|cu2|#ed0000,#ffffff,#0050f0|la7 af3|1|atletismo luta beisebol basquete
SKN|kn|São Cristóvão e Névis|jm|#009e49,#ce1126,#fcd116|af1|0|atletismo
LCA|lc|Santa Lúcia|jm|#66ccff,#fcd116,#111111|af1|1|atletismo
VIN|vc|São Vicente e Granadinas|jm|#0072c6,#fcd116,#009e60|af1|0|
SUR|sr|Suriname|nl2|#377e3f,#ffffff,#b40a2d|af6 sa4|0|natacao
TTO|tt|Trinidad e Tobago|jm|#ce1126,#111111,#ffffff|af6 sa4|1|atletismo ciclismo cricket
URU|uy|Uruguai|ar|#5cb5e8,#ffffff,#0f2d6b|eu8 la2|1|futebol remo rugby
ISV|vi|Ilhas Virgens Americanas|us|#ffffff,#0050a4,#f9d616|af1|0|
AFG|af|Afeganistão|af|#d32011,#111111,#007a36|me1|0|cricket taekwondo
BRN|bh|Bahrein|sa|#ce1126,#ffffff,#8a0c1a|me6 et4|1|atletismo luta
BAN|bd|Bangladesh|bd|#006a4e,#f42a41,#ffffff|sa1|0|cricket arco
BHU|bt|Butão|np|#ff8000,#ffd520,#ffffff|sa1|0|arco
BRU|bn|Brunei|my|#f7e017,#111111,#cf1126|se1|0|
CAM|kh|Camboja|kh|#032ea1,#e00025,#ffffff|se1|0|
HKG|hk|Hong Kong|hk|#de2910,#ffffff,#8a180a|as1|2|esgrima natacao ciclismo badminton
IRQ|iq|Iraque|ar1|#007a3d,#ffffff,#ce1126|me1|0|peso futebol
JOR|jo|Jordânia|ar1|#ffffff,#ce1126,#007a3d|me1|1|taekwondo
KUW|kw|Kuwait|sa|#007a3d,#ffffff,#ce1126|me1|0|tiro
KGZ|kg|Quirguistão|kz|#e8112d,#ffef00,#8a0b1c|ca1|2|luta boxe judo
LAO|la|Laos|th|#ce1126,#002868,#ffffff|se1|0|
LBN|lb|Líbano|ar1|#ed1c24,#ffffff,#00a651|me1|0|tiro
MDV|mv|Maldivas|bd|#d21034,#007e3a,#ffffff|sa1|0|badminton
MGL|mn|Mongólia|mn|#c4272f,#015197,#f9cf02|ca1 as1|2|judo luta boxe
MYA|mm|Mianmar|mm|#fecb00,#34b233,#ea2839|se1|0|
NEP|np|Nepal|np|#dc143c,#003893,#ffffff|sa1|0|taekwondo cricket
PRK|kp|Coreia do Norte|kr|#ed1c27,#ffffff,#024fa2|as1|2|peso luta tenis_mesa ginastica saltos
OMA|om|Omã|sa|#db161b,#ffffff,#008000|me1|0|cricket
PLE|ps|Palestina|ar1|#ffffff,#007a3d,#ce1126|me1|0|
QAT|qa|Catar|sa|#8a1538,#ffffff,#5c0f27|me6 af4|1|atletismo handebol volei_praia tiro
KSA|sa|Arábia Saudita|sa|#006c35,#ffffff,#0a4a28|me1|0|taekwondo
SGP|sg|Singapura|sg|#ef3340,#ffffff,#a81c28|as7 se2 sa1|1|tenis_mesa vela natacao badminton
SRI|lk|Sri Lanka|lk|#8d153a,#ffb700,#00534e|sa1|0|cricket atletismo
SYR|sy|Síria|ar1|#007a3d,#ffffff,#ce1126|me1|0|peso
TJK|tj|Tajiquistão|uz|#cc0000,#ffffff,#006600|ca5 me5|1|judo boxe luta
TLS|tl|Timor-Leste|ao|#dc241f,#ffc726,#111111|se1|0|
TKM|tm|Turcomenistão|uz|#00843d,#d22630,#ffffff|ca1|0|peso judo
UAE|ae|Emirados Árabes Unidos|sa|#ffffff,#00732f,#ff0000|me1|0|judo tiro
VIE|vn|Vietnã|vn|#da251d,#ffff00,#8f1510|se6 as4|1|tiro peso taekwondo
YEM|ye|Iêmen|ar1|#ce1126,#ffffff,#111111|me1|0|
ALB|al|Albânia|al|#e41e20,#111111,#ffffff|eu1|1|luta peso
AND|ad|Andorra|es|#10069f,#fedd00,#d50032|eu1|0|canoagem
ARM|am|Armênia|am|#d90012,#f2a800,#0033a0|eu5 me5|2|peso luta ginastica boxe
BLR|by|Belarus|ru|#ce1720,#007c30,#ffffff|eu1|2|atletismo trampolim luta remo
BIH|ba|Bósnia e Herzegovina|rs|#002f6c,#fecb00,#ffffff|eu1|1|judo handebol
BUL|bg|Bulgária|bg|#ffffff,#00966e,#d62612|eu1|2|luta peso ginastica boxe
CYP|cy|Chipre|gr|#ffffff,#d57800,#4e5b31|eu1|1|vela tiro
EST|ee|Estônia|ee|#0072ce,#111111,#ffffff|eu1|1|esgrima remo atletismo
ISL|is|Islândia|is|#02529c,#ffffff,#dc1e35|eu1|1|handebol
KOS|xk|Kosovo|al|#244aa5,#d0a650,#ffffff|eu1|2|judo
LAT|lv|Letônia|lv|#9e3039,#ffffff,#6a1f26|eu1|1|bmx basquete volei_praia
LIE|li|Liechtenstein|at|#002b7f,#ce1126,#ffd83d|eu1|0|
LTU|lt|Lituânia|lt|#fdb913,#006a44,#c1272d|eu1|2|basquete remo atletismo pentatlo
LUX|lu|Luxemburgo|lu|#00a1de,#ffffff,#ed2939|eu1|1|tenis_mesa ciclismo
MLT|mt|Malta|mt|#cf142b,#ffffff,#8a0d1d|eu1|0|tiro
MDA|md|Moldávia|ro|#0046ae,#ffd200,#cc092f|eu1|1|canoagem luta judo
MON|mc|Mônaco|fr|#ce1126,#ffffff,#8a0b1a|eu1|0|
MNE|me|Montenegro|rs|#c40308,#d3ae3b,#ffffff|eu1|1|handebol polo
MKD|mk|Macedônia do Norte|mk|#d20000,#ffe600,#8a0000|eu1|1|luta taekwondo handebol
RUS|ru|Rússia|ru|#ffffff,#0039a6,#d52b1e|eu8 ca2|4|luta ginastica esgrima ritmica artistico natacao volei
SMR|sm|San Marino|it|#5eb6e4,#ffffff,#1c5f8c|eu1|0|tiro
SVK|sk|Eslováquia|sk|#0b4ea2,#ffffff,#ee1c25|eu1|2|canoagem tiro
ASA|as|Samoa Americana|pa2|#000066,#ffffff,#bd1021|pa1|0|
COK|ck|Ilhas Cook|pa2|#00247d,#ffffff,#009a44|pa1|0|
FSM|fm|Micronésia|pa2|#75b2dd,#ffffff,#1b4f7a|pa1|0|
GUM|gu|Guam|ph|#00297b,#c62139,#ffffff|pa5 se5|0|luta
KIR|ki|Kiribati|pa2|#ce1126,#fcd116,#003f87|pa1|0|peso
MHL|mh|Ilhas Marshall|pa2|#003893,#dd7500,#ffffff|pa1|0|
NRU|nr|Nauru|pa2|#002b7f,#ffc61e,#ffffff|pa1|0|peso
PLW|pw|Palau|pa2|#0099ff,#ffff00,#ffffff|pa1|0|
PNG|pg|Papua-Nova Guiné|pg|#ce1126,#fcd116,#111111|pa1|0|rugby peso
SAM|ws|Samoa|pa2|#002b7f,#ce1126,#ffffff|pa1|0|rugby peso
SOL|sb|Ilhas Salomão|pg|#0051ba,#fcd116,#215b33|pa1|0|futebol
TGA|to|Tonga|pa2|#c10000,#ffffff,#8a0000|pa1|0|rugby
TUV|tv|Tuvalu|pa2|#009cde,#fedd00,#ffffff|pa1|0|
VAN|vu|Vanuatu|pg|#d21034,#009543,#fdce12|pa1|0|volei_praia
"""

# Bancos de nomes: comuns no país, sem repetir nome e sobrenome de atletas conhecidos lado a lado.
N = {
"ao": ["Adilson Carlos Edgar Hélder Nelson Paulo Osvaldo Geraldo Domingos Armando Valdemar Leonel Ivandro Celso Gelson Elias Délcio Manuel", "Albertina Marília Natália Azenaide Isabel Luísa Helena Celestina Teresa Joana Magda Ruth Vilma Wuta Cristina Stélvia Lurdes Edna", "dos_Santos Neto Fernandes Domingos João Manuel Miguel António Sebastião Tavares Pascoal Cardoso Lopes Mendes Semedo Évora Bernardo Kiala Paulino Cabral"],
"wf": ["Arnaud Cédric Franck Hervé Ibrahim Junior Kossi Landry Marcel Ousmane Patrick Rodrigue Serge Thierry Ulrich Wilfried Yannick Stéphane", "Aïcha Bernadette Carine Désirée Estelle Fatou Grâce Hortense Joëlle Marie_Laure Nadège Odile Rosine Sandrine Vanessa Yvette Clarisse Murielle", "Kouassi Koné Mbarga Ngono Essomba Kouamé Yao Traoré Ouédraogo Sawadogo Mensah Agbeko Mabiala Ilunga Kabongo Tchamba Fotso Bamba Nzamba Moussavou"],
"sn": ["Abdoulaye Alioune Babacar Cheikh Demba El_Hadji Ibrahima Lamine Mamadou Modou Moussa Ousmane Pape Saliou Seydou Souleymane Youssouf Boubacar", "Adama Aïssatou Aminata Awa Binta Coumba Fatou Khady Kadiatou Mariama Ndèye Oumou Ramatoulaye Rokhaya Safiétou Sokhna Yacine Hawa", "Diop Ndiaye Diallo Fall Sow Ba Sarr Cissé Camara Keita Coulibaly Touré Sané Gueye Faye Barry Dembélé Sidibé Kanté Sylla"],
"gh": ["Kwame Kofi Kwabena Kojo Yaw Emmanuel Samuel Isaac Benjamin Joseph Prince Richard Ebenezer Nana Francis Abdul Clement Desmond", "Abena Akosua Ama Efua Adwoa Esther Grace Janet Mary Patience Gifty Comfort Deborah Hannah Martha Naomi Vida Winifred", "Mensah Owusu Boateng Asante Appiah Amoah Osei Agyeman Addo Ofori Sarpong Quaye Koroma Kamara Sesay Weah Tetteh Acheampong Bangura Darko"],
"rw": ["Jean_Claude Eric Olivier Emmanuel Thierry Innocent Félicien Pascal Dieudonné Moïse Samuel Valens Egide Prosper", "Francine Claudine Alice Jeanne Diane Yvonne Clémentine Salomé Marthe Beatha Solange Xaverine Agnès Rahel", "Niyonkuru Nduwimana Habimana Uwimana Mugisha Hakizimana Nkurunziza Ndayishimiye Bizimana Iradukunda Uwase Manirakiza Niyonsaba Nsengiyumva Hitimana"],
"tz": ["Emmanuel Gabriel Alphonce Felix Simon Juma Hamisi Joseph Ramadhani Amani Baraka Saidi Failuna Yohana", "Magdalena Neema Jackline Rehema Asha Zainab Failuna Mwanaidi Happiness Upendo Halima Grace Anna Sarah", "Mwakasege Shauri Komba Mushi Massawe Simbu Mrema Lyimo Kimaro Mwita Juma Hassan Nyambui Chacha Panga"],
"za2": ["Tendai Tapiwa Blessing Sipho Thabo Lerato Mpho Chanda Kabwe Mwansa Tafadzwa Ngoni Themba Khotso Limpho Bonginkosi Chikondi Brighton", "Chipo Rutendo Tariro Nyasha Lindiwe Nomvula Thandiwe Mutale Barbra Grace Palesa Lineo Makhosi Chisomo Memory Precious Kudakwashe Loveness", "Moyo Ncube Sibanda Dube Banda Phiri Mwale Tembo Chirwa Dlamini Nkosi Mokoena Mohapi Chikwanda Zulu Mulenga Mhlanga Musonda Ndlovu Kunda"],
"so": ["Abdi Ali Ahmed Hassan Ibrahim Ayanleh Mohamud Yusuf Farah Moumin Liban Bashir Omar Said", "Hodan Fatuma Amina Ifrah Hibo Safia Sahra Ayan Zahra Maryan Khadra Nimco Hawa Ubah", "Abdullahi Mohamed Ali Hassan Warsame Farah Guled Jama Souleiman Omar Duale Bouh Aden Waberi Ismail"],
"ss": ["Deng Majok Kuol Garang Marial Bul Wenyen Peter Santino Akoldah Gatluak Lual James Jackson", "Achol Nyagoa Rose Margret Lucia Akon Adut Nyakim Abuk Aluel Awien Perina Viola Mary", "Deng Gatkuoth Akot Machar Garang Malual Lual Ajak Mayen Majak Kuany Wol Gai Biar Chol"],
"mg": ["Andry Hery Jaona Lova Mamy Rivo Tojo Toky Hasina Faneva Fabrice Eric Tiana Rado", "Bodo Fanja Haingo Lalaina Mialy Noro Rosina Soa Tahina Voahangy Holy Elodie Rotsy Zo", "Rakoto Rabe Randria Rasoanaivo Ravelo Razafy Andriamanana Rakotondrabe Ramaroson Ratsimba Andriantsoa Razanakoto Rajaona Rasolofo Ramanantsoa"],
"mu": ["Jean_Yves Bruno Jérémie Fabrice Noa Richarno Kennedy Georgie Julien Sébastien Rajiv Vikash Clarel Dylan", "Kate Aurélie Marie_Noëlle Anaïs Priscilla Sabrina Roilya Noémi Felicity Karen Devina Sweta Magali Lissa", "Ramdin Dookun Lagesse Colin Paul Ganesh Ramsamy Lebrasse Souchon Labiche Bibi Appadoo Moutia Ah-Wan Foo_Kune Perrine"],
"ar1": ["Ahmad Ali Hussein Karrar Mustafa Mohammed Saif Omar Khaled Yazan Zaid Anas Bilal Majd Ibrahim Rami Tarek Waleed", "Dana Farah Hala Hiba Jana Lina Maya Nadine Noor Rana Reem Salma Sara Yara Zeina Hend Layal Marwa", "Al-Hassan Khalil Haddad Khoury Mansour Nasser Saleh Hamdan Darwish Issa Qasem Shahin Abboud Sabbagh Zaidan Al-Najjar Barakat Yousef Hijazi Fares"],
"sa": ["Abdulaziz Abdullah Ahmed Faisal Hamad Khalid Mansour Mohammed Nasser Omar Saeed Salem Saud Sultan Turki Yousef Bader Rashid", "Aisha Dalma Fatima Hessa Latifa Maha Mariam Moza Noura Reem Sarah Shaikha Yasmeen Zayna Joud Lulwa Alya Raghad", "Al-Harbi Al-Otaibi Al-Mutairi Al-Shammari Al-Dosari Al-Balushi Al-Kaabi Al-Marri Al-Hajri Al-Qahtani Al-Zahrani Al-Mansouri Al-Rashidi Al-Ghamdi Al-Hammadi Al-Khalifa Al-Farsi Al-Thani"],
"af": ["Ahmad Farid Habib Jawad Karim Mahmood Najib Omid Rahim Rohullah Sami Zaki Siyar Farhad", "Farida Fariba Kimia Laila Maryam Nadia Nilofar Parwana Rahima Shabnam Tahmina Yulduz Zahra Masomah", "Ahmadi Haidari Karimi Mohammadi Nazari Noori Rahimi Rezai Sadat Safi Sharifi Stanikzai Yusufzai Zadran Popal"],
"nl2": ["Ruben Sergio Jaïr Issamade Renzo Jayden Kevin Mikel Denzel Shaquille Brandon Giovanni Ryan Nigel", "Chandni Kelly Chalain Merel Sharon Naomi Shanice Tamara Danique Joyce Romy Chantal Evita Nicole", "Pinas Croes Maduro de_Cuba Asinga Tjin Wijngaarde Kromosoeto Ramdin van_der_Biezen Tromp Kock Geerman Panneflek Biervliet"],
"pe": ["Luis José Jorge Christian Ángelo Alonso Cristhian Rubén Piero Lucca Marko Diego Renato Joaquín Rodrigo Gianfranco", "Gladys Kimberly Daniella Sol Analía Lucía Thalía Milagros Fiorella Ariana Luz Alexandra Camila Nicolle Jovana Inés", "Quispe Huamán Flores Mamani Condori Chávez Vargas Ramos Mendoza Castillo Salazar Paredes Tejeda Pacheco Rojas Choque Aguilar Bravo"],
"ce": ["Carlos José Luis Kevin Brandon Óscar Rodrigo Erick Gerald Kenneth Andrés Alonso Jefferson Adrián Fernando Bryan Mynor Allan", "Andrea Adriana Brisa Daniela Gabriela Karla Leilani María_José Noelia Paola Sofía Valeria Yessenia Atheyna Génesis Keiry Melissa Ximena", "Hernández Castillo Vargas Mora Rodríguez Barrondo Ordóñez Alvarado Zelaya Maldonado Reyes Solano Quesada Bonilla Pineda Mejía Portillo Espinoza Cordero Archibold"],
"ht": ["Jeffrey Samuel Dayana Wilner Ricardo Steeve Jean_Marc Ronald Evens Hantz Woodson Frantz Emmanuel Kervin", "Melissa Lynnzee Mulern Emelia Nerilia Corventina Roseline Sherly Kethna Danielle Phiseline Batcheba Tabita Aniya", "Jean-Baptiste Pierre Joseph Louis Charles Saint-Fleur Desrosiers Dorvil Alcindor Toussaint Célestin François Mondésir Jeudy Etienne"],
"py": ["Javier Derlis Fernando Óscar Santiago Matías Fabrizio Alejandro César Marcos Julio Ramón Hernán Blas", "Verónica Nicole Alejandra Luana Paola Camila Jessica Fátima Lourdes Ana_Paula Montserrat Rocío Sofía Lía", "Benítez González Villalba Cáceres Ayala Duarte Ramírez Insfrán Cardozo Riveros Ortellado Giménez Franco Alonso Moreno"],
"cu2": ["José Javier Luis Franklin Darian Ángel Wesley Steven Yarimar Sebastián Jaime Jomar Héctor Eladio Nelson Ismael", "Jasmine Adriana Mónica Gabby Rachell Amanda Franshina Natalia Alondra Brenda Melanie Yaimé Paola Kiana Lizbeth Ada", "Rivera Colón Ortiz Vázquez Meléndez Camacho Maldonado Cruz Santiago Rosario Pagán Figueroa Marrero Nieves Báez Quiñones Cotto Arroyo"],
"bd": ["Ruman Tamim Shakib Mahmud Rakib Imran Sagor Abdullah Jahid Nasir Sohel Tanvir Hassan Rafiq", "Diya Beauty Nasrin Sharmin Sumaiya Farzana Rumana Fathimath Aminath Mabia Jannatul Salma Shirin Mariyam", "Islam Hossain Rahman Ahmed Khatun Akter Chowdhury Hasan Sarkar Mia Alam Siddique Karim Mohamed Rasheed Ali"],
"np": ["Bishal Dipendra Gaurika Kushal Ram Sonam Tshering Karma Nima Rajan Sagar Suraj Lam Kinley", "Asmita Anjali Karma Lamu Manita Nisha Pema Sangita Santoshi Sushmita Dechen Tashi Kinzang Phupu", "Shrestha Gurung Tamang Rai Thapa Magar Lama Bista Dorji Wangchuk Tshering Wangmo Chaudhary Karki Sherpa Adhikari"],
"kh": ["Sokha Chamroeun Dara Piseth Rithy Vannak Samnang Bunna Sothea Kosal Visal Makara Veasna Phearom", "Sreymom Chanthy Bopha Kunthea Sophea Sreypov Rachana Davin Kanha Malis Pich Nary Leakhena Seavmey", "Sok Chea Heng Keo Lim Meas Nhem Oum Phan Prak Seng Sorn Tep Vong Ung"],
"hk": ["Ka-long Chun-yiu Ho-tung Wai-kit Siu-hang Tsz-wai Kin-man Yu-hin Chi-ho Long-hei Man-kit Cheuk-yiu Lok-yin Hin-chun", "Siobhán Wai-sze Hoi-kei Sin-yan Man-wai Tsz-ka Ka-yan Wing-yan Lok-yan Yuen-ting Suet-ying Hiu-lam Kei-yau Ching-yu", "Chan Cheung Lee Ng Wong Lam Ho Tang Leung Kwok Yip Chow Lau Tse Choi Fung Kwan Law"],
"mn": ["Batbayar Bat-Erdene Ganbold Tömör-Ochir Otgonbayar Bayarsaikhan Enkhtuya Temüülen Chinzorig Altangerel Dulguun Tsendochir Baasandorj Erdenebat", "Bavuudorj Bolortuya Khongorzul Otgontsetseg Tserennadmid Enkhriilen Undram Lkhagvasüren Mönkhbat Sumiya Anujin Oyuntsetseg Pürevsüren Nomin", "Batsaikhan Ganbaatar Dorj Purevdorj Lkhagvadorj Tsogtbaatar Erdenebileg Baatar Gantulga Sükhbaatar Munkhjargal Enkhbold Davaadorj Batmönkh Narantsetseg"],
"mm": ["Aung Kyaw Min Zaw Thiha Phyo Ye Htet Naing Myo Win Kaung Yan Soe", "Aye Thet Su Khin May Nandar Hnin Ei Thuzar Wai Zin Moe Phyu Yamin", "Aung Kyaw Htun Lwin Oo Tun Win Naing Htwe Myint Zaw Soe Maung Than Hlaing"],
"sg": ["Joseph Jonathan Max Kean Ryan Zheng_Wei Teong Wei_Jie Ethan Izaac Darren Marcus Quah Jun_Hao", "Tianwei Shanti Mengyu Jia_Min Amita Kimberly Yu_Ling Rachel Letitia Cheryl Nicole Hui_Min Amanda Xin_Yi", "Lim Tan Lee Ng Ong Wong Goh Chua Chan Koh Teo Ang Yeo Tay Quah Pereira Rahman"],
"lk": ["Yupun Niluka Kusal Dinesh Chamara Aruna Nimal Kasun Matthew Milka Pathum Sanjeewa Dilshan Ruwan", "Tharushi Dilhani Nimali Kavindi Susanthika Chamari Hiruni Sachini Ganga Dhilmi Upamalika Sadeesha Malsha Inoka", "Fernando Perera Silva Jayasinghe Karunaratne Bandara Dissanayake Rathnayake Herath Wijesinghe Gunawardena Abeykoon Senanayake Lekamge Weerasinghe"],
"vn": ["Quang_Vinh Văn_Đương Huy_Hoàng Tiến_Minh Văn_Tùng Đức_Phước Minh_Quân Hoàng_Nam Thanh_Tùng Trọng_Nghĩa Việt_Anh Đình_Khôi Xuân_Trường Công_Minh", "Thu_Vinh Ánh_Viên Thị_Oanh Mỹ_Tiên Kim_Tuyền Thùy_Linh Thanh_Thảo Hồng_Hạnh Ngọc_Trâm Bích_Hường Thị_Duyên Mai_Phương Thanh_Nga Lan_Anh", "Nguyễn Trần Lê Phạm Hoàng Huỳnh Phan Vũ Võ Đặng Bùi Đỗ Hồ Ngô Dương Lý Trịnh"],
"al": ["Arben Erion Islam Zelimkhan Briken Luan Dritan Ermal Alban Besnik Driton Akil Lum Izmir", "Distria Nora Majlinda Loriana Laura Erëza Blerta Luiza Franka Evagjelia Gresa Arbnora Fiona Dea", "Krasniqi Gashi Berisha Hoxha Gjakova Kelmendi Shala Morina Dervishi Leka Bajrami Hasani Beqiri Rama Çela Osmani"],
"am": ["Artur Simon Hovhannes Aram Vazgen Tigran Gor Narek Karen Hayk Davit Samvel Malkhas Slavik", "Elen Ani Hripsime Yelena Nazik Izabella Arpine Lusine Mariam Tatev Siranush Gayane Varsik Anahit", "Harutyunyan Martirosyan Petrosyan Sargsyan Hovhannisyan Grigoryan Khachatryan Davtyan Karapetyan Minasyan Avetisyan Galstyan Aleksanyan Bachkov Gevorgyan"],
"ru": ["Aleksandr Aleksey Andrey Artyom Denis Dmitry Ivan Kirill Maksim Mikhail Nikita Pavel Roman Sergey Timur Vladislav Yegor Zaur", "Aleksandra Alina Anastasia Anna Darya Ekaterina Irina Kristina Ksenia Maria Olga Polina Sofia Svetlana Tatyana Valeria Veronika Yulia", "Ivanov Smirnov Kuznetsov Popov Vasilyev Petrov Sokolov Mikhailov Fyodorov Morozov Volkov Lebedev Semyonov Yegorov Pavlov Kozlov Stepanov Orlov Makarov Zakharov", "Ivanova Smirnova Kuznetsova Popova Vasilyeva Petrova Sokolova Mikhailova Fyodorova Morozova Volkova Lebedeva Semyonova Yegorova Pavlova Kozlova Stepanova Orlova Makarova Zakharova"],
"bg": ["Aleksandar Bozhidar Dimitar Georgi Ivaylo Karlos Kiril Lyubomir Nikolay Petar Semen Stefan Todor Tsvetan Valentin", "Antoaneta Boryana Desislava Evelina Gabriela Ivet Kaloyana Lora Mihaela Nevena Simona Stanimira Stiliana Viktoria Yuliya", "Ivanov Georgiev Dimitrov Petrov Nikolov Hristov Stoyanov Todorov Iliev Angelov Vasilev Marinov Kolev Novikov Bozhilov", "Ivanova Georgieva Dimitrova Petrova Nikolova Hristova Stoyanova Todorova Ilieva Angelova Vasileva Marinova Koleva Krasteva Bozhilova"],
"ee": ["Rasmus Karl Kristjan Magnus Tõnu Allar Johannes Siim Robert Martin Kaur Hans Erik Mattias Henri", "Katrina Irina Julia Kelly Liis Kristin Maicel Reena Karoli Triin Eneli Laura Ksenija Kadri Anett", "Tamm Saar Sepp Mägi Kask Kukk Rebane Ilves Pärn Koppel Luik Oja Raudsepp Jänes Kallas Lepik"],
"is": ["Anton Guðni Hákon Ómar Aron Gísli Bjarki Hilmar Ásgeir Viktor Sindri Janus Elliði Kristján", "Edda Erna Guðlaug Snæfríður Ásdís Hafdís Eygló Aníta Thea Sandra Steinunn Hrafnhildur Vigdís Thelma", "Jónsson Sigurðsson Guðmundsson Gunnarsson Ólafsson Einarsson Magnússon Kristjánsson Björnsson Pálsson Stefánsson Arnarsson", "Jónsdóttir Sigurðardóttir Guðmundsdóttir Gunnarsdóttir Ólafsdóttir Einarsdóttir Magnúsdóttir Kristjánsdóttir Björnsdóttir Pálsdóttir Stefánsdóttir Arnardóttir"],
"lv": ["Jānis Mārtiņš Edgars Kārlis Nauris Agnis Rihards Mareks Toms Andris Kristers Artūrs Gatis Roberts Emīls", "Anete Tīna Līna Laura Madara Elīna Vineta Aija Sanita Gunta Ilze Kristīne Agate Baiba Paula", "Bērziņš Kalniņš Ozoliņš Jansons Liepiņš Krūmiņš Balodis Eglītis Zariņš Pētersons Vītols Kļaviņš Vanags Lācis", "Bērziņa Kalniņa Ozoliņa Jansone Liepiņa Krūmiņa Balode Eglīte Zariņa Pētersone Vītola Kļaviņa Vanaga Lāce"],
"lt": ["Mykolas Andrius Danas Domantas Edgaras Giedrius Justinas Lukas Mantas Rokas Saulius Simonas Tadas Tomas Vytautas", "Rūta Dominika Donata Viktorija Kamilė Ieva Laura Liveta Milda Modesta Monika Austėja Gintarė Kotryna Živilė", "Kazlauskas Jankauskas Petrauskas Stankevičius Butkus Balčiūnas Žukauskas Rimkus Gudaitis Navickas Šimkus Alekna Mažeika Urbonas", "Kazlauskaitė Jankauskaitė Petrauskaitė Stankevičiūtė Butkutė Balčiūnaitė Žukauskaitė Rimkutė Gudaitytė Navickaitė Šimkutė Aleknaitė Mažeikaitė Urbonaitė"],
"lu": ["Luka Alex Bob Charel Kevin Michel Raphaël Tom Gilles Ben Yannick Ken Julien Pol", "Christine Sarah Patrizia Mandy Marie Jenny Vera Nina Julie Kim Anne Lena Fabienne Liz", "Weber Schmit Muller Wagner Hoffmann Thill Kirsch Reuter Klein Majerus Schneider Wirtz Bertemes Faber Kieffer"],
"mt": ["Matthew Luke Gianluca Karl Andrew Neil Rodney Malcolm Carl Nicky Benjamin Steve Mark Julian", "Eleanor Rosalie Amy Yasmin Rachel Kirsten Lara Janet Sasha Eve Katryna Martina Charlene Gabriella", "Borg Camilleri Vella Farrugia Zammit Galea Micallef Grech Attard Spiteri Azzopardi Mifsud Chetcuti Gatt Caruana"],
"mk": ["Magomedgadji Dejan Stefan Filip Kiril Borko Goce Risto Ivan Nikola Dario Jovan Martin Marko", "Miljana Ana Ivana Sara Dragana Simona Elena Mia Marija Teodora Kristina Jovana Natalija Viktorija", "Nikolovski Stojanovski Trajkovski Petrovski Dimitrovski Jovanovski Georgievski Ristovski Mitrevski Kuzmanovski Lazarov Kirkov Pop-Lazarov Iliev", "Nikolovska Stojanovska Trajkovska Petrovska Dimitrovska Jovanovska Georgievska Ristovska Mitrevska Kuzmanovska Lazarova Kirkova Ilieva Todorovska"],
"sk": ["Matej Jakub Adam Samuel Marek Peter Denis Erik Juraj Ladislav Michal Csaba Tajmuraz Alexander Jozef Richard", "Zuzana Jana Monika Eliška Danka Nina Tamara Viktória Barbora Emma Mária Rebecca Alexandra Lucia Simona Petra", "Baláž Beňuš Hudák Kováč Horváth Varga Tóth Nagy Molnár Polák Lukáč Novotný Škantár Grigar Zelenák Myšák", "Balážová Beňušová Hudáková Kováčová Horváthová Vargová Tóthová Nagyová Molnárová Poláková Lukáčová Novotná Škantárová Grigarová Zelenáková Myšáková"],
"pa2": ["Sione Viliami Tevita Pita Semisi David Ruben Iosefa Losalio Tauvela Maihi Karalo Itaetae Wesley Alama Lini Ioane Kaimana", "Mele Sinevalu Ana Teatao Lavinia Kaingaue Losa Sela Malia Taiana Lupe Seini Moana Tiare Vaitupu Iuniarra Feagaiga Leilani", "Fonua Taufatofua Lolohea Tuipulotu Vaipulu Katoatau Fatialofa Opeloge Tuilagi Moala Tapu Leota Faleolo Ngirmang Kaminaga Teariki Tautai Sipaia"],
"pg": ["Morea Steven Toea Nelson Karo Dika Ephraim Kaiwa Robert Pala Ryan Moses Willie John_Kenny", "Leonie Rellie Loa Toea Kari Dika Miriam Ryley Sharon Olive Elizabeth Betty Jenly Paulini", "Kari Baru Toua Kaputin Loi Kapo Kassman Wini Tegu Maha Joe Pata Mael Tari Boi Wagi"],
}

# A tradição real por prova: do mais forte para o menos forte, olhando pódios de Jogos e Mundiais recentes.
P = {
"100m": "USA JAM GBR CAN BOT KEN RSA ITA TTO NGR JPN CUB BAH GHA CIV BRA CHN FRA GER ANT",
"100m_f": "JAM USA LCA GBR NGR CIV GER SUI BAH TTO POL NED BRA CHN GAM NZL FRA AUS ITA HUN",
"110mb": "USA JAM JPN CUB FRA ESP CHN ITA BRA GBR GER SUI SEN BRN POL BEL CYP BAR CAN HUN",
"100mb_f": "USA JAM PUR NGR NED FRA SUI POL BAH HUN CUB BLR GBR IRL CRC CIV FIN AUS GER ESP",
"4x100": "USA GBR GER FRA JAM NGR TTO CHN SUI POL AUS CAN NED CIV BRA ITA ESP BAH GHA CUB",
"4x100_m": "USA CAN RSA GBR JPN ITA FRA JAM CHN GER GHA BRA AUS NED NGR TTO BAH THA POL KEN",
"distancia": "USA GER JAM NGR ITA SRB UKR GBR FRA COL AUS BUR ROU ESP POR BRA IND LAT SUI ROU",
"distancia_f": "USA GER JAM NGR ITA SRB UKR GBR FRA COL AUS BUR ROU ESP POR BRA IND LAT SUI SWE",
"triplo": "ESP JAM POR ITA BUR CUB USA CHN BRA AZE GER ALG FRA TTO ROU IND GUY TUR NZL ZIM",
"triplo_m": "ESP JAM POR ITA BUR CUB USA CHN BRA AZE GER ALG FRA TTO ROU IND GUY TUR NZL ZIM",
"triplo_f": "VEN DMA CUB JAM ESP USA UKR POR FRA GRE KAZ ROU SLO BUL GER BRA TUR ITA ISR POL",
"altura": "UKR AUS GER ITA POL SLO SRB SWE USA MNE BUL CRO SVK CYP CZE NZL BLR LCA JPN EST",
"altura_m": "NZL USA QAT ITA KOR UKR JAM JPN GER BAH CUB BEL AUS BUL SUI CAN POL CZE SVK MEX",
"vara": "SWE USA GRE PHI NOR FRA NED AUS GER TUR POL CHN BRA GBR BEL LAT CZE COL JPN KOR",
"vara_f": "AUS USA CAN GBR SLO GRE NZL SUI FIN ITA FRA CZE SWE GER NOR CHN IRL CUB BLR BRA",
"peso_arr": "USA JAM ITA NZL BRA NGR SRB BIH MEX CZE POL CRO GER ROU EGY RSA CAN AUS NED BLR",
"peso_arr_f": "GER NZL CHN USA CAN SWE NED POR JAM POL HUN MDA TTO BLR CRO ROU FIN NGR CMR BUL",
"disco": "USA CHN CRO NED GER CUB FRA NGR ITA MDA BRA POR UKR JAM AUS GRE POL IND SRB SLO",
"disco_m": "JAM LTU AUS SLO SWE GER AUT SAM ROU IRI ITA USA BEL FRA POL CHI CYP BRA NZL EST",
"martelo": "CAN HUN UKR POL FRA USA NOR CHI ITA GBR FIN GRE CRO MEX EGY TUR GER JPN BLR UZB",
"martelo_f": "CAN USA CHN POL FIN FRA ITA AZE UKR SWE DEN ROU NOR SRB HUN TUR IRL GER GRE BLR",
"dardo": "PAK IND GRN CZE GER TTO KEN BRA FIN JPN MDA LAT EGY POL UKR POR LTU SRI SWE BLR",
"dardo_f": "JPN COL RSA CZE AUS LAT NOR SRB URU GRE CRO CHN GER POL TUR BLR BRA UKR AUT FIN",
"800m": "GBR KEN ETH USA RSA SUI UGA JAM FRA POL AUS ITA MAR BEL GER CUB LTU SLO BOT NED",
"800m_m": "KEN CAN USA ALG FRA BOT ESP ITA GBR POL SWE AUS BEL MAR TUN ETH IRL BIH CRO GER",
"maratona": "ETH KEN MAR TAN UGA BRN ITA JPN ISR ERI GER GBR USA FRA BEL CHN MEX LES BRA PER",
"maratona_f": "NED ETH KEN USA JPN ISR BRN GBR AUS ROU CHN GER MEX PER ITA ESP PRK ERI NAM UKR",
"natacao": "USA AUS CHN FRA CAN HUN ITA GBR JPN SWE NED GER ROU IRL RSA BRA KOR RUS HKG GRE LTU POL",
"50livre": "AUS FRA USA GBR ROU TTO BRA ITA POL NED SUI UKR CAN CRO CAY HUN GRE GER",
"50livre_f": "SWE AUS CHN USA POL DEN NED GBR FRA EGY ITA FIN BRA GER CAN BAH",
"100costas": "AUS USA CAN GBR FRA CHN HKG ITA ESP HUN NED BRA RSA JPN SWE",
"100costas_m": "ITA CHN USA RUS GRE GBR ESP FRA ROU RSA HUN JPN ISR POL BRA AUS",
"100peito": "RSA CHN USA IRL ITA LTU EST GER RUS NED GBR JPN MEX BIH SWE",
"100peito_f": "ITA GBR USA CHN NED JPN KGZ AUT AUS LTU GER RUS TUR BLR",
"100borboleta": "USA CHN SWE CAN GER AUS FRA GBR BIH POL JPN BRA DEN BEL",
"100borboleta_m": "HUN CAN SUI AUS USA JPN BUL FRA POL NED CHN SRB ITA AUT GUA",
"200medley": "FRA GBR CHN USA HUN SUI JPN CAN NZL ISR GRE AUS ESP BRA",
"200medley_f": "CAN USA AUS GBR CHN HUN ISR JPN SUI NZL SVK IRL FRA ITA",
"aguas": "NED AUS ITA HUN BRA GER USA ESP FRA MON CHN ARG POR EGY SVK ECU",
"aguas_m": "HUN GER ITA FRA USA AUS ECU GBR ESP GRE JPN BRA MEX CHN CAN TUN",
"remo": "GER NED GBR GRE NZL SUI BEL LTU BLR NOR CRO CUB AUS ITA SRB BUL USA DEN CHN",
"remo_f": "NED NZL LTU GBR AUS USA ROU IRL AUT GER CZE FRA CAN SUI BUL PUR DEN CHN",
"canoagem": "NZL HUN DEN GER POL BEL AUS CAN CHN SRB ESP POR FRA SWE UKR LTU CHI ARG",
"canoagem_m": "BRA CZE GER CHN MDA HUN ESP ROU POL FRA CUB ITA UKR GEO LTU CAN UZB",
"slalom_k1_m": "ITA FRA GBR SLO CZE GER SVK SUI NZL POL ESP USA AUT AUS JPN MAR",
"slalom_k1_f": "AUS POL GBR GER FRA CZE ITA SLO SVK BRA NZL AND ESP UKR AUT USA SUI NED CHN",
"slalom_x_m": "NZL GBR GER FRA SUI CZE SVK SLO ITA USA AUT POL ESP BRA AUS",
"slalom_x_f": "AUS FRA GBR CZE GER POL ITA SVK BRA NZL SLO ESP AND UKR USA SUI",
"estrada": "BEL FRA NED DEN SLO GBR ITA ECU SUI ESP LAT COL AUS USA GER NOR ERI CZE KAZ CAN",
"estrada_f": "USA NED BEL HUN ITA DEN AUT POL GER GBR FRA SUI AUS CAN NZL ESP LUX CUB RWA MRI",
"keirin": "NED AUS NZL GBR GER HKG COL JPN CAN FRA BEL MEX POL CHN UKR SUR TTO",
"keirin_m": "NED AUS GBR JPN FRA ISR COL MAS GER SUR TTO CHN POL NZL CZE",
"mtb_m": "GBR FRA RSA SUI NZL ITA BRA CZE GER ESP DEN CHI USA ROU AUT",
"mtb_f": "FRA USA SWE NED AUT SUI GBR ITA CAN AUS HUN CZE GER BRA SLO",
"triatlo": "FRA SUI GBR GER BER USA NED BEL AUS ITA ESP BRA AUT JPN CAN",
"triatlo_m": "GBR NZL FRA NOR GER POR HUN BRA AUS USA ESP ITA BEL SUI SWE CAN JPN MEX",
"arco": "KOR CHN FRA USA GBR TPE GER IND JPN MEX NED TUR ITA MAS UKR INA BRA ESP MDA",
"arco_m": "KOR USA GER TUR ITA BRA GBR IND FRA JPN TPE CHN BAN NED KAZ CAN ESP MEX",
"pistola": "KOR IND CHN SRB HUN GRE UKR TUR VIE IRI GER THA UZB BUL FRA MEX",
"pistola_f": "KOR IND VIE TUR HUN CHN FRA SRB GRE IRI GER THA GEO UKR BUL INA",
"carabina": "KOR CHN SUI NOR FRA KAZ USA GER IND POL HUN ISR SLO CRO ARG",
"carabina_m": "CHN SWE CRO KAZ IND KOR GER HUN USA ISR NOR ITA CZE FRA PER",
"skeet": "USA TPE ITA IND GRE KUW CYP EGY DEN CZE NOR SWE QAT GBR AUS CHI ARG FIN",
"skeet_f": "CHI GBR USA ITA CHN GER CYP SVK KAZ THA FRA FIN NZL SWE CZE AUS",
"golfe": "USA GBR JPN KOR NOR ESP IRL FRA AUS CAN SWE NZL COL RSA CHI GER TPE AUT IND",
"golfe_f": "NZL GER CHN KOR USA JPN THA AUS SWE PHI TPE GBR FRA MEX SUI IND COL IRL",
"peso_m": "CHN GEO BUL USA INA ITA ARM COL UZB BRN TUR IRI KAZ EGY LAT SAM PRK MDA CUB",
"peso_f": "CHN NOR KOR USA THA TPE ROU COL ECU PRK EGY DOM VEN IND UKR GBR CAN PHI TUR MEX",
"saltos": "CHN GBR MEX AUS USA CAN PRK JPN GER ITA UKR DOM ESP MAS NZL FRA SWE CUB BRA",
"trampolim": "CHN GBR JPN CAN BLR USA AZE FRA POR GEO ESP NZL GER MEX EGY COL",
"ginastica": "USA JPN CHN ITA GBR BRA FRA UKR PHI ROU KOR CAN NED IRL TUR ALG HUN CRO ARM ISR TPE",
"mesa": "USA BRA KOR CHN BUL MEX CAN GBR FRA ITA JPN PRK PAN HUN UKR",
"salto_m": "PHI ARM GBR KOR USA UKR JPN CHN TUR IRL BRA BUL ISR ITA GEO",
"solo": "BRA USA ROU ITA GBR JPN CHN FRA NED GER ALG BEL ESP IRL",
"solo_m": "PHI ISR GBR CHN KAZ JPN ITA USA UKR ESP HUN GUA TUR KOR",
"trave": "ITA CHN USA BRA ROU JPN GBR NED FRA GRE BEL CAN AUS UKR",
"paralelas": "CHN UKR JPN GER USA TUR GBR COL ITA CYP SUI ARM BRA TPE",
"barra": "JPN COL CHN USA CRO KAZ TPE GER CUB BRA SUI GBR CYP LTU",
"ritmica": "GER BUL ITA UKR RUS ISR UZB BRA CHN AZE ESP FRA HUN ROU SLO KAZ GRE POL",
"artistico": "CHN USA ESP JPN FRA CAN ITA UKR AUT MEX GRE AUS NED EGY KAZ RUS ISR",
"boxe_m": "UZB CUB USA FRA AUS ESP DOM KAZ GBR UKR GEO ALG BUL TJK IND BRA IRL CPV EGY MEX",
"boxe_f": "IRL CHN FRA ALG TPE POL KOR PHI TUR BRA IND USA PRK AUS KAZ THA COL PAN CAN MAR HUN",
"tkd": "KOR HUN CHN THA IRI FRA CRO TUR CIV BRA USA GBR SRB BEL SVK UZB TUN CAN MEX ESP",
"tkd_m": "UZB KOR IRI JOR TUN ITA FRA BRA GBR DEN EGY AZE USA CRO ESP CUB NIG SVN MEX AUS",
"espada": "FRA ITA CHN POL HKG KOR HUN UKR EST ISR SUI USA EGY JPN SGP ESP BRA",
"espada_m": "JPN FRA ITA HUN KAZ EGY CZE UKR SUI VEN USA CHN ISR EST HKG KOR",
"judo_m": "JPN GEO FRA KAZ AZE UZB KOR BRA MDA TJK BEL ITA ISR ESP MGL CUB UKR AUT TUR",
"judo_f": "JPN FRA ITA CRO SLO KOS BRA KOR CAN MGL ISR MEX GER CUB SWE PUR CHN NED POR UZB",
"luta": "IRI USA JPN GEO UZB BRN TUR AZE KAZ KGZ ARM CUB PUR ALB SRB IND BUL HUN GRE MGL",
"luta_f": "JPN USA CHN CUB KGZ ECU TUR IND MGL NOR COL UKR CAN PRK MDA ROU NGR HUN GER BUL KAZ TUN",
"tenis_m": "ESP SRB ITA GER USA GBR AUS FRA CZE ARG NOR CAN POL GRE BRA CRO SUI BUL CHI JPN",
"tenis_f": "CHN POL USA CRO KAZ CZE GER BLR ITA ESP UKR JPN SVK ROU FRA TUN BRA GBR SUI CAN",
"mesa_m": "CHN SWE FRA JPN BRA GER KOR TPE EGY SLO NGR DEN HKG CRO IND POR POL KAZ",
"mesa_f": "CHN JPN KOR GER HKG IND ROU EGY PUR FRA TPE SGP PRK AUT USA LUX BRA POL",
"badminton": "KOR CHN JPN ESP INA TPE THA DEN IND MAS CAN USA SGP TUR SCO GER VIE",
"badminton_m": "DEN CHN THA MAS INA TPE IND JPN SGP KOR HKG FRA CAN GUA IRL ISR",
"squash": "EGY ENG FRA NZL PER WAL MAS COL USA MEX GER SUI IND HKG QAT SCO ESP",
"squash_f": "EGY USA MAS GBR BEL JPN HKG CAN AUS FRA NZL IND WAL EGY SUI COL",
"volei_m": "FRA POL USA ITA SLO JPN GER BRA ARG CAN SRB CUB IRI BUL UKR TUR NED EGY",
"volei_f": "ITA USA BRA TUR CHN POL JPN SRB DOM FRA NED CAN GER BEL THA CZE UKR KEN",
"praia_m": "SWE GER NOR QAT BRA NED ESP USA POL CUB ITA CZE AUT AUS CHI FRA MAR",
"praia_f": "BRA CAN SUI AUS USA LAT GER ESP NED ITA POL CHN FRA JPN CZE PAR",
"fut_m": "ESP FRA MAR ARG EGY JPN PAR USA BRA GER ENG MEX NGR KOR POR SEN URU CMR UZB",
"fut_f": "USA BRA GER ESP CAN JPN FRA COL AUS SWE GBR NED NGR CHN NZL ZAM KOR NOR",
"futsal_m": "BRA ARG POR ESP IRI UKR FRA ITA KAZ RUS MAR PAR THA VEN CRO JPN URU",
"futsal_f": "BRA ESP POR ARG ITA JPN IRI THA COL POL HUN UKR PAR MAR PHI",
"areia_m": "BRA POR ITA SEN BLR ESP IRI JPN TAH ARG PAR OMA UAE FRA MEX SUI",
"areia_f": "BRA ESP POR UKR ENG POL USA ITA CZE ARG SUI NED",
"hand_m": "DEN GER FRA SWE SLO ESP NOR EGY CRO HUN POR ISL QAT ARG BRA JPN BRN AUT",
"hand_f": "NOR FRA DEN HUN SWE GER BRA NED ESP MNE ROU ANG SLO KOR CRO POL JPN",
"hoq_m": "NED GER IND ESP BEL AUS GBR ARG NZL IRL RSA FRA JPN PAK MAS KOR",
"hoq_f": "NED CHN ARG BEL AUS GER GBR ESP IND JPN USA NZL IRL RSA KOR CHI",
"polo_m": "SRB CRO USA HUN GRE ESP ITA AUS MNE FRA ROU JPN GEO CAN GER",
"polo_f": "ESP AUS NED USA HUN CAN GRE ITA CHN FRA ISR NZL CRO JPN",
"lax_m": "USA CAN JPN GBR AUS ISR JAM GER ITA IRL HKG CZE",
"lax_f": "USA CAN AUS GBR JPN NZL ISR GER CZE IRL HKG ITA",
"basq_m": "USA FRA SRB GER CAN AUS GRE BRA SLO LTU ESP LAT ARG SSD PUR ITA DOM JPN",
"basq_f": "USA FRA AUS BEL GER SRB ESP CHN CAN NGR JPN PUR BRA ITA MLI KOR HUN",
"b3_m": "NED FRA LTU LAT SRB USA POL CHN GER SUI AUT MGL ESP PUR BRA",
"b3_f": "GER ESP USA CAN CHN AUS FRA AZE NED HUN POL ITA MGL LTU ROU",
"rug_m": "FRA FIJ RSA AUS NZL ARG IRL USA KEN SAM GBR URU JPN ESP CAN",
"rug_f": "NZL CAN USA AUS FRA CHN IRL BRA FIJ GBR RSA JPN ESP KEN COL",
"flag_m": "USA MEX AUT SUI ITA JPN FRA GER PAN CAN DEN ISR BRA GBR",
"flag_f": "USA MEX GBR CAN JPN AUT ESP ITA PAN GER BRA FRA AUS ISR",
"surfe_m": "BRA FRA AUS PER USA JPN MAR RSA ITA MEX ESP INA PUR NZL ESA",
"surfe_f": "USA BRA FRA CRC PUR AUS ESP POR RSA NZL ISR PER CHN CAN",
"skate_rua_m": "JPN USA FRA BRA SVK CAN CHN SRB ARG POR PER ITA RSA COL",
"skate_rua_f": "JPN CHN BRA AUS USA CAN NED PHI ESP FRA ITA PER POL THA",
"skate_park_m": "AUS USA BRA ITA FRA ESP PUR DEN JPN GBR GER ARG CAN",
"skate_park_f": "AUS JPN GBR BRA USA FIN ESP CHN FRA GER BEL CAN THA",
"bmx_free_m": "ARG GBR FRA AUS USA JPN VEN CRO GER CRC HUN CAN KAZ",
"bmx_free_f": "CHN USA AUS GER GBR FRA CZE COL JPN SUI CHI LAT",
"bmx_race_m": "FRA NED AUS USA COL GBR SUI ARG LAT ECU ITA CAN BEL",
"bmx_race_f": "AUS NZL GBR SUI USA NED FRA COL LAT CAN DEN BRA",
"esc_vel_m": "INA CHN USA ITA IRI UKR KAZ KOR FRA JPN RSA POL",
"esc_vel_f": "POL CHN INA USA KOR ITA FRA ESP NZL RSA THA",
"esc_guia_m": "JPN GBR AUT FRA USA ESP KOR CZE GER ITA SLO CHN AUS",
"esc_guia_f": "SLO USA AUT JPN KOR FRA GBR ITA UKR AUS CHN GER",
"esc_boul_m": "FRA GBR JPN USA KOR ESP CZE AUT BEL GER ISR SLO",
"esc_boul_f": "SLO FRA USA GBR JPN AUT KOR ISR SRB AUS CHN BEL",
"vela_bote_m": "AUS CYP PER NZL NOR GBR CRO GER FIN FRA HUN CHI",
"vela_bote_f": "NED DEN NOR SUI GBR FRA BEL HUN SWE GRE URU USA",
"vela_wind_m": "ISR AUS NED FRA GBR ITA POL SUI ESP GER JPN THA",
"vela_wind_f": "ITA ISR GBR FRA NED CHN PER POL NZL NOR ESP",
"beisebol": "JPN USA KOR DOM VEN CUB MEX TPE PUR NED PAN CAN ISR NCA AUS COL",
"softbol": "USA JPN CAN PUR AUS MEX TPE CHN ITA NED GBR CUB",
"cricket_m": "IND AUS RSA GBR NZL PAK TTO SRI BAN AFG USA IRL ZIM NED NAM",
"cricket_f": "AUS IND NZL RSA GBR TTO SRI PAK BAN IRL THA USA ZIM",
"hip_saltos": "GER SUI NED GBR SWE FRA BEL USA IRL BRA MEX ISR AUT JPN CAN",
"hip_adestramento": "GER DEN GBR NED SWE USA FRA BEL ESP POR AUT FIN CAN AUS",
"hip_cce": "GER GBR AUS FRA NZL USA JPN BEL SUI SWE IRL ITA POL BRA",
"pent_m": "EGY JPN ITA GBR HUN KOR FRA CZE UKR MEX LTU POL GER CHN",
"pent_f": "HUN FRA KOR ITA GBR EGY MEX TUR LTU GER USA CHN GUA ESP",
"ski_m": "SUI NOR AUT BRA FRA ITA USA GER SLO CRO GRE SWE CAN FIN BUL BEL AND ESP JPN",
"ski_f": "SUI USA ITA SWE AUT NZL NOR FRA SVK CRO GER SLO CAN ALB POL CZE BIH ESP",
"ski_gigante_m": "BRA SUI NOR AUT FRA ITA USA SLO GER SWE CAN AND",
"ski_gigante_f": "ITA SWE NOR SUI USA AUT NZL CAN FRA CRO POL GER",
"ski_super_g_m": "SUI USA AUT ITA FRA NOR CAN GER SLO CZE SWE BRA",
"ski_super_g_f": "ITA FRA AUT SUI USA GER NOR CZE SLO CAN SWE POL",
"ski_descida_m": "SUI ITA AUT FRA CAN NOR USA GER SLO CZE SWE FIN",
"ski_descida_f": "USA GER ITA AUT SUI NOR FRA CZE SLO CAN SWE POL",
"snow_m": "AUT ITA GER SUI KOR BUL SLO POL FRA USA CAN CZE CHN JPN",
"snow_f": "CZE AUT GER ITA JPN SUI POL NED USA CAN UKR SLO FRA CHN",
}
# Quadro real somado de todos os Jogos: verão até Paris 2024 e inverno até Milão-Cortina 2026.
# Fonte conferida em 27/12/2026: topendsports.com (all-time medal tally); ouro do Brasil em 2026, cbsnews.com.
QV = "USA 1105 879 781,CHN 303 226 198,GBR 298 339 343,FRA 239 278 299,ITA 229 201 228,GER 213 220 255,JPN 189 162 191,HUN 187 161 182,AUS 182 192 226,SWE 151 181 182,RUS 147 125 150,NED 110 112 134,KOR 109 100 111,FIN 101 85 119,ROU 93 101 123,CUB 86 70 88,CAN 80 117 156,POL 73 93 142,NOR 65 53 53,NZL 63 40 54,BUL 57 89 85,SUI 54 81 79,ESP 53 76 58,DEN 50 80 84,BEL 47 57 63,TUR 41 29 41,BRA 40 49 81,KEN 39 44 41,UKR 38 41 72,GRE 36 46 47,RSA 28 36 31,JAM 27 39 28,IRI 27 29 32,ETH 24 16 22,AUT 22 35 44,ARG 22 27 31,CZE 22 22 28,UZB 18 8 23,PRK 16 18 27,CRO 16 15 17,IRL 15 10 17,KAZ 15 25 38,MEX 13 27 37,GEO 13 15 19,BLR 13 30 42,THA 11 11 19,IND 10 10 21,INA 10 14 16,EST 10 9 17,SLO 10 10 11,SVK 10 14 9,EGY 9 12 20,TPE 9 11 23,AZE 9 16 31,SRB 9 8 12,BAH 8 2 6,MAR 8 5 13,ALG 7 4 9,POR 6 11 15,TUN 6 4 8,LTU 6 9 15,COL 5 16 17,UGA 5 5 3,PAK 4 3 4,HKG 4 3 6,ISR 4 6 10,DOM 4 5 6,ECU 4 4 2,LAT 4 11 6,BRN 4 3 1,CHI 3 8 4,PHI 3 5 10,VEN 3 7 9,TTO 3 5 11,NGR 3 11 13,CMR 3 1 2,ZIM 3 4 1,KOS 3 1 1,LUX 2 1 0,URU 2 2 6,PUR 2 2 8,FIJ 2 1 1,MGL 2 12 17,QAT 2 2 5,ARM 2 11 9,BER 1 0 1,PER 1 3 1,PAN 1 1 2,SGP 1 2 3,CRC 1 1 2,VIE 1 3 1,CIV 1 1 3,GUA 1 1 1,SYR 1 1 2,SUR 1 0 1,BOT 1 2 1,JOR 1 2 1,MOZ 1 0 1,GRN 1 1 3,UAE 1 0 1,BDI 1 1 0,DMA 1 0 0,LCA 1 1 0,TJK 1 1 5,ISL 0 2 2,GUY 0 0 1,LBN 0 2 2,SRI 0 2 0,HAI 0 1 1,AFG 0 0 2,GHA 0 1 4,IRQ 0 0 1,SMR 0 1 2,SEN 0 1 0,MAS 0 8 7,TAN 0 2 0,ZAM 0 1 2,BAR 0 0 1,KUW 0 0 3,NIG 0 1 1,PAR 0 1 0,SUD 0 1 0,ISV 0 1 0,KSA 0 2 2,CYP 0 2 0,GAB 0 1 0,TOG 0 0 1,BUR 0 0 1,MRI 0 0 1,SAM 0 1 0,TGA 0 1 0,ALB 0 0 2,DJI 0 0 1,NAM 0 5 0,CPV 0 0 1,KGZ 0 5 8,MDA 0 3 7,MKD 0 1 1,TKM 0 1 0,ERI 0 0 1,MNE 0 1 0"
QI = "NOR 166 146 135,USA 126 133 104,GER 112 104 78,CAN 82 79 81,AUT 76 96 96,SWE 73 57 64,SUI 69 56 65,RUS 55 57 58,NED 63 56 48,FIN 45 66 70,ITA 52 49 70,FRA 49 51 61,KOR 36 34 19,CHN 27 36 29,JPN 22 35 43,GBR 15 6 18,CZE 12 13 13,BLR 8 7 5,POL 7 10 10,AUS 9 9 7,SLO 6 9 13,CRO 4 6 1,SVK 4 4 2,EST 4 3 2,UKR 3 2 4,HUN 2 2 6,LIE 2 2 6,BEL 2 2 5,NZL 2 4 3,LAT 1 4 7,KAZ 2 3 4,BUL 1 2 5,ESP 2 1 5,UZB 1 0 0,LUX 0 2 0,PRK 0 1 1,DEN 0 2 0,ROU 0 0 1,BRA 1 0 0"


def main():
    pasta = sys.argv[1]
    arq = RAIZ + "/data/paises.json"
    paises = json.load(open(arq, encoding="utf-8"))["paises"]
    arq_nomes = RAIZ + "/data/nomes.json"
    with open(arq_nomes, encoding="utf-8") as src:
        catalog = json.load(src)
    tem = {c["cod"]: c for c in paises}
    for l in T.strip().split("\n"):
        cod, iso, nome, nomes, cores, gente, nivel, fortes = l.split("|")
        # Preserva o repertório local ao renovar as delegações. Se o país
        # for novo, tenta a chave local antes do banco regional original.
        local = tem.get(cod, {}).get("nomes", "loc_" + cod.lower())
        if local in catalog:
            nomes = local
        c = dict(cod=cod, iso=iso, nome=nome, nomes=nomes, cores=cores.split(","),
                 gente={x[:2]: int(x[2:] or 1) for x in gente.split()}, nivel=int(nivel), fortes=fortes.split())
        if cod in tem:
            tem[cod].update(c)
        else:
            paises.append(c)
            tem[cod] = c
    for c in paises:
        shutil.copy("%s/flags/4x3/%s.svg" % (pasta, c["iso"]), "%s/assets/flags/%s.svg" % (RAIZ, c["cod"]))
    assert len(tem) == len(paises) == 206, len(paises)
    json.dump({"paises": paises}, open(arq, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    changed = False
    for k, v in N.items():
        pool = catalog.setdefault(k, {})
        for campo, texto in zip(["m", "f", "s", "sf"], v):
            if campo not in pool:
                pool[campo] = list(dict.fromkeys(x.replace("_", " ") for x in texto.split()))
                changed = True
    if changed:
        with open(arq_nomes, "w", encoding="utf-8") as out:
            json.dump(catalog, out, ensure_ascii=False, indent=0)
    falta = [c["cod"] for c in paises if c["nomes"] not in catalog]
    assert not falta, falta
    # Inglaterra, Escócia e Gales competem juntas; território sem delegação própria sai da lista
    troca = {"ENG": "GBR", "SCO": "GBR", "WAL": "GBR", "SVN": "SLO", "TAH": ""}
    pot = {}
    for k, v in P.items():
        l = list(dict.fromkeys(troca.get(x, x) for x in v.split()))
        l = [x for x in l if x]
        ruim = [x for x in l if x not in tem]
        assert not ruim, (k, ruim)
        pot[k] = l
    json.dump(pot, open(RAIZ + "/data/potencias.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    q = {}
    for nome, t in [("verao", QV), ("inverno", QI)]:
        for l in t.split(","):
            cod, o, p, b = l.split()
            assert cod in tem, cod
            q.setdefault(cod, {})[nome] = [int(o), int(p), int(b)]
    json.dump(q, open(RAIZ + "/data/quadro.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    ids = [e for e in json.load(open(RAIZ + "/data/esportes.json", encoding="utf-8"))["esportes"]]
    sem = [e["id"] for e in ids if not any(k in pot for k in (e["id"], e["id"][:-2] if e["id"][-2:] in ("_m", "_f") else e["id"], e["forte"]))]
    print(len(paises), "delegações,", len(catalog), "bancos de nomes,", len(pot), "listas de tradição,", len(q), "países no quadro; provas sem lista:", sem)


main()
