import json,shutil,os
RAIZ=os.path.abspath(os.path.join(os.path.dirname(__file__),'..','..'))+'/'; P=RAIZ+''
# código|iso|nome|nomes|cores (1,2,3)|aparência|nível|fortes
T='''BRA|br|Brasil|br|#ffd21f,#0b8a3e,#1546a0|la5 af3 eu2|3|volei volei_praia futebol judo skate surfe vela ginastica
USA|us|Estados Unidos|us|#1c2b5e,#c8102e,#ffffff|eu5 af4 la1 as1|5|natacao atletismo basquete ginastica tiro luta softbol flag golfe
CHN|cn|China|cn|#d8121f,#ffd400,#ffffff|as1|5|saltos tenis_mesa peso badminton tiro ginastica natacao
JPN|jp|Japão|jp|#ffffff,#c4122f,#1a1a2e|as1|4|judo luta skate ginastica escalada natacao beisebol badminton
GBR|gb|Grã-Bretanha|gb|#14275c,#c8102e,#ffffff|eu7 af2 sa1|4|ciclismo remo vela triatlo hipismo boxe
FRA|fr|França|fr|#1f3f94,#ffffff,#e1000f|eu6 af4|4|judo esgrima rugby handebol ciclismo natacao
AUS|au|Austrália|au|#ffcd00,#00583a,#ffffff|eu9 as1|4|natacao canoagem hoquei ciclismo bmx rugby cricket
GER|de|Alemanha|de|#f4f4f4,#1a1a1a,#d00000|eu9 me1|4|hipismo canoagem remo hoquei basquete
ITA|it|Itália|it|#1163b8,#ffffff,#0a7a3c|eu19 af1|4|esgrima volei tiro ciclismo natacao vela
NED|nl|Países Baixos|nl|#ff6a13,#ffffff,#21468b|eu8 af2|4|hoquei ciclismo remo vela natacao
KOR|kr|Coreia do Sul|kr|#ffffff,#c60c30,#003478|as1|4|arco taekwondo tiro esgrima badminton
ESP|es|Espanha|es|#c8102e,#ffc400,#14213d|eu19 af1|3|futebol canoagem vela tenis polo basquete
CAN|ca|Canadá|ca|#d80621,#ffffff,#1a1a1a|eu7 af2 as1|3|natacao atletismo rugby canoagem lacrosse
HUN|hu|Hungria|hu|#ffffff,#ce2939,#2f6b45|eu1|3|polo canoagem esgrima natacao pentatlo
NZL|nz|Nova Zelândia|nz|#141414,#ffffff,#9aa4ad|eu6 pa4|3|rugby remo canoagem ciclismo vela golfe
CUB|cu|Cuba|cu|#c8102e,#1440a0,#ffffff|af5 la5|3|boxe luta judo beisebol
JAM|jm|Jamaica|jm|#ffb81c,#00843d,#111111|af1|3|atletismo
KEN|ke|Quênia|ke|#bb0a1e,#111111,#0a7a3c|af1|3|atletismo rugby
ETH|et|Etiópia|et|#0a8a3c,#fcdd09,#d2101f|et1|2|atletismo
NOR|no|Noruega|no|#ba0c2f,#ffffff,#00205b|eu1|3|handebol atletismo triatlo volei_praia remo
SWE|se|Suécia|se|#ffcd00,#005293,#ffffff|eu9 af1|3|atletismo tenis_mesa hipismo volei_praia handebol
DEN|dk|Dinamarca|dk|#c8102e,#ffffff,#8a0f22|eu1|3|handebol badminton ciclismo vela
POL|pl|Polônia|pl|#ffffff,#dc143c,#8a1030|eu1|2|volei atletismo escalada canoagem remo
UKR|ua|Ucrânia|ua|#ffd500,#005bbb,#ffffff|eu1|2|esgrima atletismo ginastica boxe luta
ROU|ro|Romênia|ro|#fcd116,#002b7f,#ce1126|eu1|2|remo ginastica
CZE|cz|Tchéquia|cz|#11457e,#ffffff,#d7141a|eu1|2|canoagem tenis
SRB|rs|Sérvia|rs|#c6363c,#0c4076,#ffffff|eu1|2|polo basquete tenis taekwondo volei
CRO|hr|Croácia|hr|#e01a22,#ffffff,#171796|eu1|2|polo remo tenis tiro
GRE|gr|Grécia|gr|#0d5eaf,#ffffff,#0a3d73|eu1|2|atletismo ginastica polo natacao
TUR|tr|Turquia|tr|#e30a17,#ffffff,#8a0610|me5 eu5|2|luta boxe taekwondo volei arco
SUI|ch|Suíça|ch|#da291c,#ffffff,#8a1a12|eu9 af1|2|tiro ciclismo triatlo hipismo
BEL|be|Bélgica|be|#c8102e,#fdda24,#111111|eu8 af2|2|ciclismo hoquei hipismo atletismo
AUT|at|Áustria|at|#ed2939,#ffffff,#7a1420|eu1|2|vela escalada
IRL|ie|Irlanda|ie|#169b62,#ffffff,#ff883e|eu1|2|remo boxe natacao rugby hipismo
POR|pt|Portugal|pt|#c8102e,#046a38,#ffd100|eu8 af2|2|atletismo ciclismo canoagem
FIN|fi|Finlândia|fi|#ffffff,#003580,#8aa8d0|eu1|1|vela atletismo
SLO|si|Eslovênia|si|#ffffff,#005da4,#ed1c24|eu1|2|escalada judo ciclismo canoagem
GEO|ge|Geórgia|ge|#8a1538,#ffffff,#d0103a|eu5 me5|2|luta judo peso
UZB|uz|Uzbequistão|uz|#0099b5,#ffffff,#1eb53a|ca1|3|boxe luta judo taekwondo
KAZ|kz|Cazaquistão|kz|#00afca,#fec50c,#ffffff|ca1|2|boxe luta judo
IRI|ir|Irã|ir|#ffffff,#239f40,#da0000|me1|3|luta taekwondo peso
AZE|az|Azerbaijão|az|#0092bc,#e4002b,#00af66|me5 eu5|2|luta judo taekwondo
ISR|il|Israel|il|#ffffff,#0038b8,#6a8ad8|eu5 me5|2|judo ginastica vela taekwondo
EGY|eg|Egito|eg|#ce1126,#ffffff,#111111|me1|2|squash pentatlo peso handebol esgrima
MAR|ma|Marrocos|ma|#c1272d,#006233,#ffffff|me1|1|atletismo futebol
ALG|dz|Argélia|dz|#ffffff,#006633,#d21034|me1|1|boxe ginastica atletismo
TUN|tn|Tunísia|tn|#e70013,#ffffff,#8a000c|me1|1|natacao esgrima taekwondo
RSA|za|África do Sul|za|#007749,#ffb81c,#ffffff|af6 eu4|2|rugby natacao atletismo cricket
NGR|ng|Nigéria|ng|#008751,#ffffff,#00502f|af1|1|atletismo luta basquete futebol
UGA|ug|Uganda|ug|#fcdc04,#d90000,#111111|af1|1|atletismo
BOT|bw|Botsuana|bw|#6da9d2,#111111,#ffffff|af1|1|atletismo
IND|in|Índia|in|#0a62b0,#ff9933,#ffffff|sa1|2|hoquei cricket tiro luta badminton arco
PAK|pk|Paquistão|pk|#01411c,#ffffff,#6abf4b|sa1|1|atletismo cricket hoquei squash
THA|th|Tailândia|th|#241d4f,#ed1c24,#ffffff|se1|2|taekwondo peso badminton boxe
INA|id|Indonésia|id|#e70011,#ffffff,#8a000a|se1|2|badminton escalada peso
PHI|ph|Filipinas|ph|#0038a8,#ce1126,#fcd116|se1|1|ginastica boxe peso
MAS|my|Malásia|my|#fcd116,#010066,#cc0001|se7 sa3|1|badminton ciclismo squash
TPE|tw|Taipé Chinesa|cn|#1a4fa0,#ffffff,#d0103a|as1|2|badminton boxe peso taekwondo tenis_mesa
COL|co|Colômbia|co|#fcd116,#003893,#ce1126|la6 af4|2|peso bmx ciclismo boxe
ARG|ar|Argentina|ar|#75b2dd,#ffffff,#1b3b6f|eu8 la2|2|hoquei futebol vela bmx handebol rugby
MEX|mx|México|mx|#006847,#ffffff,#ce1126|la1|2|saltos boxe arco taekwondo
CHI|cl|Chile|cl|#d52b1e,#0039a6,#ffffff|la7 eu3|1|tiro volei_praia remo
ECU|ec|Equador|ec|#ffdd00,#034ea2,#ed1c24|la1|2|atletismo ciclismo peso luta
VEN|ve|Venezuela|ve|#7a1230,#fcd116,#00247d|la7 af3|1|atletismo esgrima bmx peso
DOM|do|Rep. Dominicana|cu|#002d62,#ce1126,#ffffff|af5 la5|2|atletismo boxe beisebol
FIJ|fj|Fiji|pa|#ffffff,#002868,#6ab4e0|pa1|1|rugby
'''
# Os JSONs versionados guardam as revisões locais de nomes. As tabelas
# antigas deste gerador continuam servindo de base para uma pasta vazia.
def current(filename, default):
    path = P + 'data/' + filename
    if not os.path.isfile(path):
        return default
    with open(path, encoding='utf-8') as src:
        return json.load(src)


catalog = current('nomes.json', {})
countries = current('paises.json', {'paises': []})['paises']
by_code = {c['cod']: c for c in countries}
os.makedirs(P+'assets/flags',exist_ok=True)
for l in T.strip().split('\n'):
    c,iso,n,g,cs,ap,nv,ft=l.split('|')
    local = by_code.get(c, {}).get('nomes', 'loc_' + c.lower())
    if local in catalog:
        g = local
    by_code[c] = dict(cod=c,iso=iso,nome=n,nomes=g,cores=cs.split(','),gente={x[:2]:int(x[2:] or 1) for x in ap.split()},nivel=int(nv),fortes=ft.split())
    shutil.copy(f'/tmp/npm2/package/flags/4x3/{iso}.svg',P+f'assets/flags/{c}.svg')
C = list(by_code.values())
if C != countries:
    with open(P + 'data/paises.json', 'w', encoding='utf-8') as out:
        json.dump({'paises': C}, out, ensure_ascii=False, indent=0)
N={}
def add(k,m,f,s): N[k]={'m':m.split(),'f':f.split(),'s':[x.replace('_',' ') for x in s.split()]}
add('br','Lucas Matheus Rafael Bruno Thiago Felipe Gustavo Caio Vinícius Leandro Marcelo Diego Renan Igor Wesley André Danilo Murilo Alisson Henrique João_Pedro Everton','Ana Beatriz Larissa Camila Juliana Mariana Letícia Fernanda Gabriela Rafaela Bruna Thaís Aline Carolina Jéssica Natália Débora Luana Isabela Tainá Vitória Raíssa','Silva Santos Oliveira Souza Pereira Lima Carvalho Ferreira Ribeiro Almeida Costa Gomes Martins Rocha Barbosa Nascimento Araújo Moreira Cardoso Teixeira Freitas Batista Vieira Monteiro Moura Cavalcanti Duarte Farias')
add('us','Tyler Marcus Jordan Caleb Ethan Isaiah Noah Trevor Malik Austin Derrick Cole Brandon Elijah Hunter Xavier Jalen Chase Nathan Dominic Kevin Logan','Kayla Madison Brianna Taylor Jasmine Hannah Alyssa Morgan Aaliyah Sydney Paige Imani Lauren Chelsea Haley Destiny Riley Brooke Kendra Megan Tiana Allison','Johnson Williams Carter Mitchell Brooks Parker Hayes Coleman Bennett Foster Reed Harrison Washington Sullivan Griffin Howard Ramirez Nguyen Daniels Walker Jefferson Hughes Bryant Whitaker Dawson Fletcher')
add('gb','Oliver Harry Jack Callum George Liam Connor Rhys Joshua Dominic Ewan Lewis Theo Kieran Alfie Marcus Toby Jamal','Emily Charlotte Sophie Georgia Imogen Jessica Eleanor Holly Phoebe Niamh Abigail Lucy Bethany Freya Zoe Amelia Keira Naomi','Taylor Wilson Davies Evans Thompson Wright Clarke Hughes Edwards Turner Harris Cooper Ward Bailey Campbell Fraser Pritchard Holloway Barnes Whitfield Okafor Lennox Shaw')
add('au','Lachlan Cooper Mitchell Jarrod Angus Riley Declan Beau Harrison Zac Kane Brodie Flynn Hamish Dylan Jye','Matilda Tahlia Georgia Kirra Bronte Shayna Madeline Jacinta Ellie Tegan Lani Brianna Zara Mikayla Caitlin Imogen','Smith Kelly Murphy Campbell Hardy Doyle Ferguson Lawson McKenzie Hodge Pearce Sheehan Walsh Barrett Quinn Marsh Dempsey Tran Gallagher Whelan Lockyer')
add('nz','Tama Liam Kahu Reuben Mason Jackson Wiremu Finn Caleb Nikau Joel Sione','Aroha Ruby Kiri Maia Sophie Hana Portia Grace Mereana Ella Niamh Tyla','Walker Ngata Harris Tamihere Robertson Williams Parata Matthews Cooper Hohepa Baker Paewai McLeod Tuilagi Henare Fraser')
add('ca','Liam Ethan Mathieu Tyson Olivier Aaron Jérémy Marcus Dylan Samuel Josh Graham','Chloé Madison Émilie Sarah Kylie Jessica Audrey Alexandra Rosalie Maya Hannah Brooke','Tremblay Campbell MacDonald Gagnon Roy Singh Morrison Bouchard Fraser Leblanc Chen Stewart Lavoie Thompson Grant Pelletier')
add('jm','Jermaine Oshane Tyquan Kemar Rasheed Andre Dwayne Omari Shevon Nickoy Romario Kishane','Shanice Tashana Kemesha Natoya Shericka Danielle Briana Ashanti Kerrica Janielle Tia Rushelle','Campbell Thompson Powell Williams Clarke Forbes Blackwood McLeod Francis Whyte Gordon Reid Levy Morrison Dacres Fearon')
add('fr','Hugo Lucas Théo Antoine Maxime Kévin Romain Teddy Yanis Florent Mathis Alexandre Ibrahim Benjamin Julien Sofiane','Camille Manon Léa Chloé Marine Clarisse Océane Pauline Awa Inès Mathilde Charlotte Aurélie Fatoumata Élodie Sarah','Martin Bernard Dubois Moreau Laurent Lefebvre Roux Fontaine Girard Mercier Diallo Traoré Blanchard Faure Guérin Chevalier Marchand Benali Renaud Garnier')
add('it','Lorenzo Matteo Alessandro Marco Davide Simone Federico Gabriele Riccardo Filippo Nicolò Luca Edoardo Tommaso','Giulia Sofia Martina Chiara Francesca Elisa Alessia Arianna Benedetta Valentina Ilaria Beatrice Federica Irene','Rossi Ferrari Esposito Bianchi Romano Colombo Ricci Marino Greco Bruno Gallo Conti Mancini Costa Giordano Rinaldi Lombardi Moretti Barbieri Santoro')
add('de','Lukas Jonas Felix Maximilian Leon Tobias Niklas Moritz Florian Fabian Philipp Jannik Sebastian Erik','Lena Hannah Laura Johanna Sophie Anna Franziska Marie Katharina Lisa Pauline Carolin Emma Theresa','Müller Schneider Fischer Weber Wagner Becker Hoffmann Schäfer Koch Richter Klein Wolf Neumann Schwarz Zimmermann Krüger Hartmann Vogel Brandt Seidel')
add('nl','Daan Sem Bram Thijs Jeroen Ruben Niels Sven Jorn Tijmen Lars Quinten','Femke Lotte Sanne Anouk Marit Fleur Iris Esmee Jasmijn Roos Nienke Sifan','de_Vries van_Dijk Bakker Visser Smit Meijer de_Boer Mulder Bos Vos Peters van_Leeuwen Dekker Brouwer Hendriks van_den_Berg Kuipers')
add('no','Kristian Henrik Sander Jakob Magnus Sondre Eirik Karsten Anders Mathias Oskar Emil Filip Viktor','Ingrid Nora Emma Karoline Silje Astrid Marit Henriette Sofie Thea Ida Amalie Maja Linn','Hansen Johansen Olsen Larsen Andersen Nilsen Berg Haugen Solberg Moen Strand Lindgren Dahl Lunde Bakken Nygaard')
add('se','Oscar Erik Viktor Anton Gustav Simon Linus Axel Ludvig Kristoffer Truls Hampus','Elin Sara Moa Ebba Linnea Klara Matilda Johanna Frida Tilda Agnes Wilma','Andersson Karlsson Nilsson Eriksson Lindberg Lindqvist Bergström Sjögren Holmgren Nyström Lundin Sandberg Ekström Wallin Hedlund Åberg')
add('dk','Mikkel Rasmus Kasper Frederik Emil Nikolaj Magnus Mathias Anders Jonas','Mathilde Freja Emma Line Cecilie Sara Anne_Mette Signe Julie Mia','Jensen Nielsen Pedersen Christensen Rasmussen Madsen Møller Mortensen Thomsen Østergaard Lauridsen Kjær Bach Holst')
add('fi','Mikko Eero Juho Antti Lauri Ville Tuomas Aleksi Oskari Joonas','Aino Emmi Wilma Sanni Veera Iida Noora Elina Krista Reetta','Virtanen Korhonen Nieminen Mäkinen Laine Heikkinen Koskinen Lehtonen Salonen Rantanen Karjalainen Hakala')
add('pl','Jakub Kacper Mateusz Bartosz Piotr Wojciech Kamil Tomasz Michał Dawid Łukasz','Natalia Aleksandra Katarzyna Zuzanna Magdalena Ewa Weronika Joanna Karolina Oliwia Iga','Kowalski Nowak Wiśniewski Wójcik Kamiński Lewandowski Zieliński Szymański Woźniak Dąbrowski Mazur Kaczmarek Pawlak Sikora Baran')
add('ua','Oleksandr Dmytro Andriy Maksym Bohdan Yaroslav Artem Vasyl Serhiy Illia','Olha Yaroslava Kateryna Maryna Anastasiia Iryna Daryna Yuliia Oksana Viktoriia','Shevchenko Kovalenko Bondarenko Tkachenko Kravchenko Oliynyk Lysenko Marchenko Savchenko Melnyk Rudenko Petrenko Hrytsenko Bilous')
add('ro','Andrei Mihai Alexandru Ionuț Ștefan Cristian Florin Marius Răzvan Tudor','Ioana Andreea Maria Simona Ana Denisa Larisa Bianca Magdalena Roxana','Popescu Ionescu Popa Stan Dumitru Radu Munteanu Ciobanu Rusu Cozma Moldovan Enache Lungu Bodnar')
add('cz','Jakub Tomáš Ondřej Lukáš Jan Martin Vojtěch Filip Adam Petr','Tereza Kateřina Barbora Karolína Lucie Markéta Eliška Adéla Veronika Klára','Novák Dvořák Černý Procházka Kučera Veselý Horák Němec Marek Pokorný Fiala Beneš Sedláček Krejčí')
add('rs','Nikola Stefan Marko Luka Miloš Dušan Filip Aleksandar Vuk Ognjen','Milica Jovana Ana Tijana Ivana Teodora Maja Jelena Sara Katarina','Jovanović Petrović Nikolić Marković Đorđević Stojanović Ilić Pavlović Milošević Popović Simić Lazić Vuković')
add('hr','Ivan Luka Marin Josip Ante Domagoj Tin Mateo Duje Karlo','Ana Lucija Petra Ivana Marta Tena Dora Sandra Lea Mia','Horvat Kovačević Babić Marić Jurić Novak Knežević Vuković Perković Šimić Božić Radić Pavić')
add('si','Rok Žan Jan Luka Matej Anže Primož Tim Nejc Gal','Janja Tina Ana Maja Urša Eva Nika Katja Lara Špela','Novak Horvat Kovačič Krajnc Zupančič Potočnik Kos Golob Vidmar Kralj Rozman Bizjak')
add('hu','Bence Máté Kristóf Dávid Ádám Balázs Gergő Áron Tamás Szabolcs','Zsófia Eszter Réka Boglárka Luca Anna Katalin Dorina Petra Vivien','Nagy Kovács Tóth Szabó Horváth Varga Kiss Molnár Németh Farkas Balogh Papp Lakatos Szilágyi')
add('gr','Giorgos Dimitris Nikos Kostas Panagiotis Christos Alexandros Vasilis Miltos Stefanos','Eleni Maria Katerina Anna Sofia Ioanna Dimitra Christina Despina Zoe','Papadopoulos Nikolaidis Georgiou Vlachos Dimitriou Karagiannis Pappas Makris Antoniou Economou Kostas Samaras')
add('tr','Mehmet Emre Yusuf Burak Kerem Taha Ömer Hakan Rıza Buse','Zeynep Elif Merve Ayşe Büşra Ebrar Hande İrem Melisa Nur','Yılmaz Kaya Demir Çelik Şahin Yıldız Aydın Özdemir Arslan Doğan Kılıç Aslan Koç Kurt')
add('ch','Lukas Marco Jan Nico Simon Fabian Luca Silvan Reto Yannick','Nina Lea Sarah Chiara Julie Michelle Jolanda Vanessa Sina Livia','Müller Meier Schmid Keller Weber Huber Schneider Meyer Steiner Fischer Brunner Baumann Frei Zürcher')
add('be','Wout Jasper Thibault Remco Arthur Simon Robbe Pieter Ismaël Loïc','Lotte Nafissatou Emma Julie Noor Elise Fien Marie Hanne Charlotte','Peeters Janssens Maes Jacobs Mertens Willems Claes Goossens Wouters De_Smet Dubois Lambert Kabongo')
add('at','Lukas David Jakob Matthias Felix Stefan Julian Alexander','Anna Lena Jessica Magdalena Lara Katharina Sophie Verena','Gruber Huber Bauer Wagner Pichler Steiner Moser Mayer Hofer Leitner Berger Fuchs')
add('ie','Conor Rhys Daniel Fintan Aidan Paul Cian Mark Jack Darragh','Aoife Kellie Mona Sanita Rhasidat Sinéad Ciara Niamh Róisín Orla','Murphy Kelly O’Sullivan Walsh Byrne Ryan O’Connor Doyle McCarthy Gallagher Doherty Kennedy Lynch')
add('es','Pablo Álvaro Sergio Alejandro Javier Adrián Hugo Marcos Iván Rubén Carlos Jordan','Lucía Paula María Sara Alba Marta Carmen Irene Andrea Nerea Ona Laia','García Fernández González Rodríguez López Martínez Sánchez Pérez Gómez Ruiz Navarro Torres Ortega Molina Castro Iglesias')
add('pt','Diogo Tiago Rui João Pedro Gonçalo Miguel Nuno Afonso Iúri','Inês Patrícia Catarina Mariana Filipa Joana Rita Beatriz Teresa Auriol','Silva Fernandes Pinto Pimenta Marques Lopes Mendes Correia Ferreira Rodrigues Nogueira Tavares Antunes Évora')
add('co','Santiago Juan Andrés Sebastián Camilo Yeison Daniel Mateo Carlos Óscar','Valentina Daniela Mariana Laura Catalina Yuberjen Paola Natalia Sara Ingrid','Rodríguez Martínez Gómez Ramírez Mosquera Moreno Hernández Valencia Arboleda Restrepo Quintero Mena Caicedo Zapata')
add('ar','Agustín Facundo Nicolás Matías Lautaro Tomás Santiago Joaquín Franco Ignacio','Agustina Delfina Florencia Rocío Julieta Eugenia Victoria Sofía Micaela Camila','González Fernández López Díaz Romero Sosa Torres Álvarez Ruiz Giménez Benítez Acosta Medina Herrera Ferrari')
add('mx','Diego Emiliano Alejandro Osmar Luis Rodrigo Carlos Juan Iván Miguel','Alejandra Fernanda Valeria Paola Gabriela Ximena Ana Mariana Daniela Prisca','Hernández García Martínez López González Ramírez Flores Rivera Torres Vázquez Jiménez Olvera Celaya Cruz')
add('cl','Marco Esteban Benjamín Cristóbal Matías Nicolás Vicente Tomás','Francisca Catalina Antonia Javiera Martina Constanza Isidora Macarena','González Muñoz Rojas Díaz Pérez Soto Contreras Silva Sepúlveda Morales Grimalt Fuentes')
add('ec','Brian Richard Alex Daniel Jefferson Glenda Kevin José','Neisi Angie Lucía Glenda Ángela Tamara Marizol Karla','Pintado Carapaz Quiñónez Ortiz Zambrano Cedeño Mina Morocho Caiza Palacios Montaño Preciado')
add('ve','Daniel José Keydomar Rubén Julio Luis Ángel Reiner','Yulimar Anyelyn Yoselin Alejandra Naryury Rosa Génesis Yaritza','Rojas Mayora Limardo González Pérez Rodríguez Vallenilla Benítez Dhers Navarro Salazar')
add('cu','Yoelvis Arlen Erislandy Lázaro Luis Rafael Yunier Julio Roniel Ángel','Yaimé Idalys Leyanis Yarisley Milaymis Yusneylis Rosa Arlenis Elizabet Mayra','Hernández López Rodríguez Pérez Cruz Álvarez Fernández Martínez Orta Mendoza Peñalver Guzmán Despaigne Valdés')
add('ke','Emmanuel Amos Benjamin Reynold Julius Daniel Timothy Kelvin Vincent Abel Eliud Ferdinand','Faith Beatrice Mary Hellen Peres Mercy Judith Agnes Brigid Winfred Janeth Margaret','Kiprop Cheruiyot Kipkemboi Rotich Korir Chepkoech Wanyonyi Kiplagat Jepchirchir Koech Sang Kiptoo Mutua Otieno Omondi')
add('et','Selemon Berihu Lamecha Tamirat Yomif Hagos Samuel Kenenisa Muktar Telahun','Gudaf Tigst Letesenbet Freweyni Tsigie Sifan Almaz Birke Medina Senbere','Barega Aregawi Girma Tola Kejelcha Gebrhiwet Tefera Bekele Edris Haile Tsegay Assefa Hailu Gidey')
add('ng','Chukwuebuka Emeka Tobi Oluwaseun Divine Favour Udodi Enoch Chidi Kayode','Tobi Blessing Ese Favour Ruth Odunayo Hannah Rosemary Ini Chioma','Okafor Adeyemi Ofili Amusan Oduduru Nwachukwu Eze Balogun Onyekwere Oborududu Ogunleye Umeh Ibrahim Musa')
add('ug','Joshua Jacob Oscar Joel Stephen Victor','Peruth Winnie Sarah Mercyline Stella Prisca','Cheptegei Kiplimo Chelimo Nakaayi Chemutai Kissa Ayikoru Mugisha Okello')
add('bw','Letsile Collen Bayapo Isaac Leungo Thabo','Amantle Christine Galefele Lydia Oarabile','Tebogo Ndori Makwala Kebinatshipi Montsho Moroko Sibanda Pesela Nkobolo')
add('za','Akani Wayde Chad Lythe Bradley Siya Luvo Pieter Thabo Gift','Tatjana Caster Bianca Lara Prudence Wenda Kaylene Ashleigh Zintle Nomsa','van_der_Merwe Botha Nkosi Dlamini Smith Mokoena Naidoo Pretorius Simbine Mahlangu Coetzee Khumalo du_Plessis Leotlela')
add('ar2','x','x','x')
add('eg','Ahmed Mohamed Mahmoud Karim Ziad Omar Youssef Ali Abdelrahman Mostafa','Sara Nour Mariam Hania Giana Feryal Salma Aya Radwa Habiba','Hassan Elsayed Ibrahim Farouk Mansour Abdelaziz Shaaban Gaber Fathy Kamal Elgendy Khalil Saleh')
add('ma','Soufiane Achraf Hamza Yassine Abdelati Zakaria Othmane Ilias','Fatima_Zahra Khadija Hiba Imane Oumaima Ghizlane Nora Yasmine','El_Bakkali Benali Idrissi Amrani Alaoui Tahiri El_Fassi Bouzid Chakir Ziani Lahlou')
add('dz','Djamel Yasser Mohamed Riyad Bilel Oussama Walid Sofiane','Imane Kaylia Amina Lydia Roumaissa Hanane Sarra Meriem','Sedjati Triki Belkadi Benchabane Khelifi Boukerche Hamidi Mansouri Zerrouki Meziane Haddad')
add('tn','Ahmed Ayoub Fares Khalil Mohamed Aymen','Ons Marwa Inès Azza Sarra Emna','Hafnaoui Jendoubi Ferjani Trabelsi Ben_Salah Gharbi Jaziri Hamdi Mabrouk Chaabane')
add('ir','Hassan Mohammad Amir Reza Arian Mehran Alireza Hossein Saeid Mahdi','Nahid Mobina Zahra Kimia Parisa Hanieh Shirin Fatemeh Elnaz Sara','Yazdani Rahimi Karimi Hosseini Ahmadi Moradi Salimi Zare Mohammadi Rostami Geraei Sadeghi Ebrahimi')
add('az','Hidayat Rustam Zelym Hasrat Gashim Alfonso Murad Orkhan','Mariya Anna Irina Aysel Leyla Nigar Gunay Sabina','Heydarov Aliyev Mammadov Huseynov Jafarov Hasanov Guliyev Magomedov Orujov Rzayev')
add('il','Artem Tom Peter Yonatan Adam Omer Daniel Ido','Inbar Raz Linoy Sharon Avishag Gili Yarden Noa','Cohen Levi Mizrahi Peretz Biton Friedman Reuveny Kantor Shapira Katz Avraham Dolgopyat')
add('ge','Lasha Giorgi Lukhumi Ilia Luka Varlam Geno Beka Levan','Eteri Nino Mariam Salome Ana Tamar Eka','Beridze Kapanadze Lomidze Maisuradze Gelashvili Giorgadze Tsiklauri Kvaratskhelia Petriashvili Bekauri Matcharashvili')
add('uz','Bakhodir Abdumalik Ulugbek Razambek Asadkhuja Diyora Lazizbek Akbar','Diyora Gulnoza Svetlana Sevara Nilufar Madina Zulfiya','Jalolov Khalokov Rashitov Mullojonov Abdullaev Karimov Yusupov Tashkentov Ergashev Rakhimov Saidov')
add('kz','Yeldos Daniyar Aslanbek Demeu Nurbek Gusman Islam Beibit Ruslan','Nazym Aigerim Dina Alexandra Zhansaya Madina Saltanat Aida','Smetov Shymbergenov Nurmaganbetov Zhakypov Oralbay Kyrgyzbayev Tulegenov Abdrakhmanov Seitkali Iskakov Bekov')
add('in','Neeraj Arjun Rohan Vikram Aman Lakshya Harmanpreet Sandeep Rahul Anish Karthik Swapnil','Mirabai Priya Anjali Manu Sakshi Deepika Jyothi Kavita Nisha Ankita Meera Sindhu','Sharma Singh Kumar Patel Reddy Nair Chopra Yadav Rao Gupta Verma Iyer Das Phogat Rawat Shetty')
add('pk','Arshad Hamza Bilal Usman Faisal Imran Noor Asim','Ayesha Kishmala Sana Fatima Mahoor Hira Zainab','Khan Nadeem Ahmed Malik Hussain Butt Iqbal Shah Raza Akhtar Qureshi')
add('th','Kunlavut Teerapong Weeraphon Thanakrit Anon Phongsakon Theerapong','Panipak Surodchana Janjaem Pornpawee Ratchanok Ploy Sirikit','Wongpattanakit Srisawat Saelim Boonmee Chaiyasit Suwannarat Phromma Kaewkam Thongchai Rattanaporn Vitidsarn')
add('id','Rizki Veddriq Eko Anthony Jonatan Fajar Kevin Rahmat','Greysia Desak Windy Gregoria Putri Ayu Apriyani Dewi','Santoso Wijaya Saputra Hidayat Pratama Nugroho Setiawan Ginting Kusuma Rahayu Lestari Juniansyah')
add('ph','Carlo Eumir Carlos John Ernest Miguel Paolo Jerwin','Hidilyn Nesthy Aira Maria Kiyomi Samantha Vanessa Elreen','Santos Reyes Cruz Bautista Villanueva Marcial Yulo Petecio Dela_Cruz Garcia Ramos Mendoza')
add('my','Aaron Lee Azizul Muhammad Zii Ng Wei','Pearly Thinaah Nurul Sivasangari Siti Goh Pandelela','Chia Tan Lim Awang Abdullah Ismail Wong Rahman Subramaniam Rinong Yusof')
add('cn','Wei Zhanle Hao Jun Tao Ming Lei Jingyuan Yifei Chen Bo Zhen Yang Kai','Yufei Hongchan Xinyu Mengfei Ting Jia Yan Lina Shuai Qian Xue Yuting Fang Rui','Wang Li Zhang Liu Chen Yang Zhao Huang Zhou Wu Xu Sun Ma Zhu Hu Guo Lin He Gao Luo')
add('jp','Haruto Daiki Kenta Ryo Yuto Takumi Shohei Kosuke Sora Hiroki Naoki Yuma Kaito Shinji','Yui Sakura Haruka Misaki Rina Ayaka Kokona Natsumi Uta Hikaru Momiji Chiaki Nanami Mai','Sato Suzuki Takahashi Tanaka Watanabe Ito Yamamoto Nakamura Kobayashi Kato Yoshida Yamada Sasaki Matsumoto Inoue Kimura Hayashi Shimizu Mori Hashimoto')
add('kr','Min-jun Woo-jin Je-deok Sang-uk Jun-ho Tae-joon Seung-min Dong-hyun Hyun-woo Ji-hoon Kyung-tae Bon-gil','Ji-in Si-hyeon Yu-jin San Se-young Ha-rim Ye-jin Min-ji Chae-young Su-hyeon Hye-jin Eun-ji','Kim Lee Park Choi Jung Kang Cho Yoon Jang Lim Han Oh Seo Shin Kwon Hwang Ahn')
add('pa','Jerry Waisea Semi Iosefo Kaminieli Ponipate Sireli Filipo','Vasiti Reapi Ana Alowesi Raijieli Lavenia Viniana Sesenieli','Tuwai Nacuqu Kunatani Masi Rasaku Loganimasi Maqala Talacolo Ulunisau Naduva Daveua Nakoci')
del N['ar2']
for k,v in N.items():
    for x in 'mf': v[x]=[y.replace('_',' ') for y in v[x]]
if not N.keys() <= catalog.keys():
    for key, names in N.items():
        catalog.setdefault(key, names)
    with open(P + 'data/nomes.json', 'w', encoding='utf-8') as out:
        json.dump(catalog, out, ensure_ascii=False, indent=0)
print(len(C), len(catalog), [c['cod'] for c in C if c['nomes'] not in catalog])
