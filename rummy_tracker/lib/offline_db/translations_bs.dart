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
  'menu_play': 'Igraj',
  'menu_continue': 'Nastavi\nrundu {n}',
  'menu_how_to_play': 'Upute',
  'menu_language': 'Jezik: bosanski',
  'players': 'Igrači',
  'ranking': 'Rang lista',
  'about_app': 'O aplikaciji Rummy Tracker',
  'background': 'POZADINA',
  'change_background': 'Promijeni pozadinu',
  'background_game_night': 'Večer za igru',
  'background_burgundy_club': 'Bordo klub',
  'background_emerald_felt': 'Smaragdno sukno',
  'background_modern_midnight': 'Moderna ponoć',

  // Player Selection Screen
  'select_players': 'Podijeli karte',
  'select_new_player': 'Novi igrač',
  'select_start': 'Započni sa {n} igrača',
  'select_min': 'Odaberi bar 2 igrača',
  'win_count_one': '1 pobjeda',
  'win_count_few': '{n} pobjede',
  'win_count_many': '{n} pobjeda',

  // Players Screen
  'next': 'SLJEDEĆE',
  'back': 'NAZAD',
  'players_card_hint': 'Okreće kartu za promjenu imena ili brisanje',
  'players_rename': 'Promijeni ime',
  'players_save_name': 'Spasi ime',
  'players_turn_back': 'Okreni nazad',
  'players_delete_title': 'Obrisati igrača {name}?',
  'players_delete_message': 'Ovo se ne može poništiti.',
  'players_delete_wins': 'Gubi se i rezultat na rang listi ({wins}). Ovo se ne može poništiti.',
  'players_delete': 'Obriši igrača',
  'players_keep': 'Zadrži igrača',
  'players_keep_title': 'Bar jedan igrač mora ostati',
  'players_keep_message': 'Dodaj nekog drugog prije nego što obrišeš igrača {name}.',
  'player_already_exists': 'Igrač već postoji!',

  // Ranking Screen
  'ranking_tab_wins': 'Pobjede',
  'ranking_tab_rate': 'Uspješnost',
  'ranking_tab_records': 'Rekordi',
  'ranking_won_of': '{won} od {played}',
  'ranking_empty': 'Još nema pobjeda. Završite igru i pobjednik dobija jednu.',
  'ranking_rate_empty': 'Uspješnost računa igre završene od sada. Završite igru da je vidite.',
  'ranking_records_empty': 'Rekordi računaju igre završene od sada. Završite igru da postavite prve.',
  'record_lowest': 'Najmanje bodova',
  'record_streak': 'Najviše pobjeda zaredom',
  'record_rummies': 'Najviše Remi rundi',
  'record_rounds': 'Najviše rundi u igri',
  'past_games': 'Prošle igre',
  'past_games_empty': 'Svaka igra koju od sada završite čuva se ovdje sa svojim listom bodova.',
  'past_game_won': 'Pobjeda: {names}',
  'ranking_reset': 'Resetuj rang listu',
  'ranking_reset_title': 'Resetovati rang listu?',
  'ranking_reset_wins': 'Svi igrači se vraćaju na 0 pobjeda. Ovo se ne može poništiti.',
  'ranking_reset_message': 'Svi igrači se vraćaju na 0 pobjeda, a sve prošle igre, uspješnost i rekordi se brišu. Ovo se ne može poništiti.',
  'ranking_reset_keep': 'Zadrži sve',
  'date_short': '{day}. {month}',
  'months': 'jan feb mar apr maj jun jul aug sep okt nov dec',

  // Tracking Screen
  'sheet_round': 'Runda {n}',
  'sheet_round_word': 'runda',
  'sheet_write': 'Upiši rundu {n}',
  'sheet_tap': 'Dodirni i upiši rundu {n}',
  'sheet_finish': 'Završi',
  'sheet_next': 'Dalje',
  'sheet_save': 'Spasi',
  'sheet_save_round': 'Spasi rundu',
  'sheet_back': 'Nazad',
  'sheet_cancel': 'Otkaži',
  'sheet_win': 'Pobjeda',
  'sheet_hand': 'Hand',
  'sheet_rummy': 'Remi',
  'sheet_sign': 'Plus ili minus',
  'sheet_delete': 'Obriši',
  'sheet_total': 'Ukupno {before} → {after}',
  'sheet_was': 'Bilo je {score}',
  'sheet_players': 'Igrači',
  'sheet_players_hint': 'Novi igrači dobijaju 0 bodova za ranije runde.',
  'sheet_players_min':
      'Za igru su potrebna najmanje 2 igrača, pa sada niko ne može biti uklonjen.',
  'sheet_remove': 'Ukloni',
  'sheet_remove_title': 'Ukloniti igrača {name}?',
  'sheet_remove_message':
      'Kolona i svi bodovi tog igrača bit će obrisani iz ove igre.',
  'sheet_add_player': 'Dodaj igrača',
  'sheet_new_name': 'Ime novog igrača',
  'sheet_add': 'Dodaj',
  'sheet_done': 'Gotovo',
  'sheet_discard_title': 'Odbaciti rundu {n}?',
  'sheet_discard_message': 'Bodovi upisani za ovu rundu bit će izgubljeni.',
  'sheet_discard': 'Odbaci rundu',
  'sheet_keep_writing': 'Nastavi upis',
  'sheet_exit_title': 'Napustiti igru?',
  'sheet_exit_message': 'Sve runde ove igre bit će izgubljene.',
  'sheet_exit': 'Napusti igru',
  'sheet_keep_playing': 'Nastavi igrati',
  'sheet_finish_title': 'Završiti igru?',
  'sheet_finish_one':
      '{names} pobjeđuje sa {score} bodova i dobija jednu pobjedu na rang listi.',
  'sheet_finish_shared':
      '{names} dijele pobjedu sa {score} bodova. Svako dobija jednu pobjedu na rang listi.',
  'sheet_and': 'i',
  'sheet_finish_game': 'Završi igru',
  'sheet_retry': 'Pokušaj ponovo',
  'invalid_score': 'Unesite cijeli broj od -2147483648 do 2147483647.',
  'score_total_overflow':
      'Ovi bodovi prelaze podržani zbir. Unesite manju vrijednost.',
  'finish_save_failed':
      'Rezultat nije sačuvan. Pokušajte ponovo da završite igru.',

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

  // How to Play
  'rules_title': 'KAKO SE IGRA',
  'rules_content':
      '1. Početak\n\n'
      'Dodajte igrače u sekciji Igrači, ili tamo dodirnite kartu da promijenite ime ili obrišete igrača. Potrebno je najmanje 2 igrača da biste započeli igru.\n\n'
      '2. Započinjanje Igre\n\n'
      'Dodirnite "Igraj", zatim dodirnite karte najmanje 2 igrača da ih okrenete. "Novi igrač" dodaje nekoga na listu. Dodirnite dugme "Započni" da počnete praćenje bodova.\n\n'
      '3. Sistem Bodovanja\n\n'
      'Bodovi se prate u rundama. Niži bodovi su bolji - igrač sa najnižim ukupnim bodovima pobjeđuje!\n\n'
      'Vrijednosti Bodovanja:\n'
      '- Obična Pobjeda: -40 bodova\n'
      '- Hand: -140 bodova\n'
      '- Remi: -500 bodova\n\n'
      'Također možete upisati bilo koje druge pozitivne ili negativne bodove na tastaturi.\n\n'
      '4. Dodavanje Rundi\n\n'
      'Dodirnite "Upiši rundu" ili prazan red ispod posljednje runde. Igrači se boduju slijeva nadesno: za pobjednika dodirnite Pobjeda, Hand ili Remi, a za ostale upišite bodove (+/− mijenja predznak). "Dalje" prelazi na sljedećeg igrača, a "Spasi rundu" završava rundu. Dodirnite bilo koje polje u rundi da pređete na njega.\n\n'
      '5. Praćenje Napretka\n\n'
      'Svaki igrač ima kolonu s mjestom i ukupnim bodovima na vrhu, a svaka runda je jedan red. Žuta kolona je u vodstvu (najmanje bodova); jednaki rezultati dijele mjesto (1., 1., 3.). Dodirnite bilo koje ranije bodove da ih ispravite.\n\n'
      '6. Završavanje Igre\n\n'
      'Kada ste spremni, dodirnite "Završi". Svi igrači s najnižim ukupnim rezultatom dijele pobjedu i svaki dobija jednu punu pobjedu u sekciji Rang lista, gdje se čuva i svaka završena igra sa svojim listom bodova.\n\n'
      '7. Dodavanje i Uklanjanje Igrača\n\n'
      'Dodirnite dugme za igrače u gornjem desnom uglu da dodate ili uklonite igrača tokom igre. Najmanje 2 igrača moraju ostati u igri.\n\n'
      '8. Stanje Igre\n\n'
      'Vaš napredak u igri se automatski čuva. Ako izađete i vratite se, možete nastaviti odakle ste stali dodirom na "Nastavi rundu" u meniju.',
};
