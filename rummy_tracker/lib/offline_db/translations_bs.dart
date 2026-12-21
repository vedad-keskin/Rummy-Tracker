const Map<String, String> bsTranslations = {
  // Google Play updates
  'update_downloading': 'Preuzimanje ažuriranja…',
  'update_ready': 'Ažuriranje je spremno',
  'update_installing': 'Instaliranje ažuriranja…',
  'update_download_failed': 'Preuzimanje je prekinuto',
  'update_install_failed': 'Ažuriranje nije instalirano',
  'update_save_failed': 'Bodovi nisu sačuvani',
  'update_downloading_detail': 'Ažuriranje se preuzima u pozadini.',
  'update_ready_detail':
      'Ponovo pokrenite Rummy Tracker za dovršetak ažuriranja.',
  'update_installing_detail': 'Čuvanje bodova i dovršavanje ažuriranja.',
  'update_download_failed_detail': 'Provjerite vezu i pokušajte ponovo.',
  'update_install_failed_detail': 'Pokušajte ponovo pokrenuti aplikaciju.',
  'update_save_failed_detail':
      'Ažuriranje je spremno. Pokušajte ponovo sačuvati bodove prije ponovnog pokretanja.',
  'update_hide': 'Sakrij ažuriranje',
  'update_later': 'Kasnije',
  'update_retry': 'Pokušaj ponovo',
  'update_restart': 'Ponovo pokreni',

  // Main Menu
  'app_title_rummy': 'REMI',
  'app_title_tracker': 'TRACKER',
  'play_now': 'IGRAJ',
  'players': 'IGRAČI',
  'ranking': 'RANG LISTA',
  'about_app': 'O aplikaciji Rummy Tracker',
  'background': 'POZADINA',
  'change_background': 'Promijeni pozadinu',
  'background_game_night': 'Večer za igru',
  'background_burgundy_club': 'Bordo klub',
  'background_emerald_felt': 'Smaragdno sukno',
  'background_modern_midnight': 'Moderna ponoć',

  // Player Selection Screen
  'select_players': 'ODABERI IGRAČE',
  'selected_min_2': 'ODABRANO (MIN. 2)',
  'no_players_found': 'NEMA IGRAČA',
  'wins': 'POBJEDE',
  'start_game': 'ZAPOČNI IGRU',

  // Players Screen
  'enter_name': 'Unesi ime',
  'edit_name': 'UREDI IME',
  'enter_new_name': 'UNESI NOVO IME',
  'cancel': 'OTKAŽI',
  'save': 'SPASI',
  'next': 'SLJEDEĆE',
  'back': 'NAZAD',
  'player_already_exists': 'Igrač već postoji!',

  // Ranking Screen
  'reset_wins': 'RESETUJ POBJEDE?',
  'reset_wins_warning':
      'Ovo će obrisati sve pobjede igrača. Ova radnja se ne može poništiti.',
  'reset': 'RESET',

  // Tracking Screen
  'points_tracker': 'PRAĆENJE BODOVA',
  'invalid_score': 'Unesite cijeli broj od -2147483648 do 2147483647.',
  'score_total_overflow':
      'Ovi bodovi prelaze podržani zbir. Unesite manju vrijednost.',
  'no_rounds': 'Spremni za bodove',
  'no_rounds_hint': 'Dodajte rundu ispod i unesite prve bodove.',
  'add_round': 'DODAJ RUNDU',
  'finish': 'ZAVRŠI',
  'add_point': 'DODAJ BOD',
  'complete': 'ZAVRŠI',
  'exit_game': 'IZAĐI IZ IGRE?',
  'exit_game_warning':
      'Imate runde u toku. Da li ste sigurni da želite izaći? Sav napredak će biti izgubljen.',
  'exit': 'IZAĐI',
  'finish_game': 'ZAVRŠI IGRU?',
  'finish_game_confirm':
      'Završiti igru? Svaki igrač s najnižim ukupnim rezultatom dobija jednu pobjedu na rang listi.',
  'finish_save_failed':
      'Rezultat nije sačuvan. Pokušajte ponovo da završite igru.',
  'retry': 'POKUŠAJ PONOVO',
  'remove_player': 'UKLONI IGRAČA?',
  'remove_player_confirm': 'iz igre? Ova radnja se ne može poništiti.',
  'remove': 'UKLONI',
  'minimum_players_required': 'Potrebna su minimalno 2 igrača',
  'player_removed': 'uklonjen/a',
  'add_player': 'DODAJ IGRAČA',
  'add_new_player': 'DODAJ NOVOG IGRAČA',
  'select_existing_player': 'ODABERI POSTOJEĆEG',
  'no_available_players': 'Svi igrači su već u sesiji',
  'player_added': 'dodan/a u sesiju',
  'edit_score': 'UREDI BOD',
  'score_updated': 'Bod ažuriran',
  'or_divider': 'ILI',
  'create_new': 'KREIRAJ NOVOG',

  // Win Screen
  'winner': 'POBJEDNIK',
  'winners': 'POBJEDNICI',
  'play_again': 'IGRAJ PONOVO',
  'score_progress': 'TOK BODOVA',
  'round': 'RUNDA',
  'return_home': 'NAZAD NA POČETAK',

  // Team Credits
  'project_lead': 'VODITELJ PROJEKTA',
  'close': 'ZATVORI',

  // Common
  'rummy': 'REMI',

  // How to Play
  'how_to_play': 'UPUTE',
  'rules_title': 'KAKO SE IGRA',
  'rules_content':
      '1. Početak\n\n'
      'Dodajte igrače u sekciji Igrači. Potrebno je najmanje 2 igrača da biste započeli igru.\n\n'
      '2. Započinjanje Igre\n\n'
      'Dodirnite "IGRAJ" i odaberite najmanje 2 igrača. Dodirnite "ZAPOČNI IGRU" da počnete praćenje bodova.\n\n'
      '3. Sistem Bodovanja\n\n'
      'Bodovi se prate u rundama. Niži bodovi su bolji - igrač sa najnižim ukupnim bodovima pobjeđuje!\n\n'
      'Vrijednosti Bodovanja:\n'
      '- Obična Pobjeda: -40 bodova\n'
      '- Hand: -140 bodova\n'
      '- Remi: -500 bodova\n\n'
      'Također možete dodati prilagođene pozitivne ili negativne bodove koristeći polje za unos.\n\n'
      '4. Dodavanje Rundi\n\n'
      'Dodirnite "DODAJ RUNDU" da počnete unositi bodove za novu rundu. Odaberite svakog igrača i unesite njihove bodove koristeći predefinisane dugmad ili prilagođeno polje za unos. Dodirnite "DODAJ BOD" da pređete na sljedećeg igrača, ili "ZAVRŠI" kada završite sa svim igračima.\n\n'
      '5. Praćenje Napretka\n\n'
      'Igrači se sortiraju uživo prema ukupnim bodovima (najniži prvi), uključujući bodove koji se unose. Jednaki rezultati dijele mjesto (1., 1., 3.). Redoslijed unosa ostaje isti tokom runde. Trenutna runda je istaknuta u teal boji. Završene runde se prikazuju kao kolone na desnoj strani.\n\n'
      '6. Završavanje Igre\n\n'
      'Kada ste spremni, dodirnite "ZAVRŠI". Svi igrači s najnižim ukupnim rezultatom dijele pobjedu i svaki dobija jednu punu pobjedu u sekciji Rang Lista.\n\n'
      '7. Uklanjanje Igrača\n\n'
      'Možete ukloniti igrače tokom igre dodirivanjem X dugmeta pored njihovog imena. Najmanje 2 igrača moraju ostati u igri.\n\n'
      '8. Stanje Igre\n\n'
      'Vaš napredak u igri se automatski čuva. Ako izađete i vratite se, možete nastaviti odakle ste stali ponovnim dodirivanjem "IGRAJ".',
};
