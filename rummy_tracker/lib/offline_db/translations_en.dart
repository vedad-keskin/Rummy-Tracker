const Map<String, String> enTranslations = {
  // Google Play updates
  'update_downloading': 'Downloading update…',
  'update_ready': 'Update ready',
  'update_installing': 'Installing update…',
  'update_download_failed': 'Download interrupted',
  'update_install_failed': 'Could not install update',
  'update_save_failed': 'Could not save your scores',
  'update_downloading_detail': 'The update downloads in the background.',
  'update_ready_detail': 'Restart Rummy Tracker to finish updating.',
  'update_installing_detail': 'Saving your scores and finishing the update.',
  'update_download_failed_detail': 'Check your connection and try again.',
  'update_install_failed_detail': 'Try restarting the app again.',
  'update_save_failed_detail':
      'Your update is ready. Retry saving before restarting.',
  'update_hide': 'Hide update',
  'update_later': 'Later',
  'update_retry': 'Try again',
  'update_restart': 'Restart',

  // Main Menu
  'app_title_rummy': 'RUMMY',
  'app_title_tracker': 'TRACKER',
  'menu_play': 'Play',
  'menu_continue': 'Continue\nround {n}',
  'menu_how_to_play': 'How to play',
  'menu_language': 'Language: English',
  'players': 'Players',
  'ranking': 'Ranking',
  'about_app': 'About Rummy Tracker',
  'background': 'BACKGROUND',
  'change_background': 'Next background',
  'background_game_night': 'Game Night',
  'background_burgundy_club': 'Burgundy Club',
  'background_emerald_felt': 'Emerald Felt',
  'background_modern_midnight': 'Modern Midnight',

  // Player Selection Screen
  'select_players': 'Deal the players in',
  'select_new_player': 'New player',
  'select_start': 'Start with {n} players',
  'select_min': 'Pick at least 2 players',
  'win_count_one': '1 win',
  'win_count_few': '{n} wins',
  'win_count_many': '{n} wins',

  // Players Screen
  'next': 'NEXT',
  'back': 'BACK',
  'players_card_hint': 'Turns the card to change the name or delete',
  'players_rename': 'Change name',
  'players_save_name': 'Save name',
  'players_turn_back': 'Turn back',
  'players_delete_title': 'Delete {name}?',
  'players_delete_message': 'This cannot be undone.',
  'players_delete_wins': '{wins} on the ranking will be deleted too. This cannot be undone.',
  'players_delete': 'Delete player',
  'players_keep': 'Keep player',
  'players_keep_title': 'Keep at least one player',
  'players_keep_message': 'Add someone else before deleting {name}.',
  'player_already_exists': 'Player already exists!',

  // Ranking Screen
  'ranking_tab_wins': 'Wins',
  'ranking_tab_rate': 'Win rate',
  'ranking_tab_records': 'Records',
  'ranking_won_of': '{won} of {played}',
  'ranking_empty': 'No wins yet. Finish a game and the winner gets one.',
  'ranking_rate_empty': 'The win rate counts games finished from now on. Finish a game to see it.',
  'ranking_records_empty': 'Records count games finished from now on. Finish a game to set the first ones.',
  'record_lowest': 'Lowest total',
  'record_streak': 'Most wins in a row',
  'record_rummies': 'Most Rummy rounds',
  'record_rounds': 'Most rounds in a game',
  'past_games': 'Past games',
  'past_games_empty': 'Every game you finish from now on is kept here with its score sheet.',
  'past_game_won': '{names} won',
  'ranking_reset': 'Reset ranking',
  'ranking_reset_title': 'Reset the ranking?',
  'ranking_reset_wins': 'Every player goes back to 0 wins. This cannot be undone.',
  'ranking_reset_message': 'Every player goes back to 0 wins, and all past games, win rates and records are deleted. This cannot be undone.',
  'ranking_reset_keep': 'Keep everything',
  'date_short': '{day} {month}',
  'months': 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',

  // Tracking Screen
  'sheet_round': 'Round {n}',
  'sheet_round_word': 'round',
  'sheet_write': 'Write round {n}',
  'sheet_tap': 'Tap to write round {n}',
  'sheet_finish': 'Finish',
  'sheet_next': 'Next',
  'sheet_save': 'Save',
  'sheet_save_round': 'Save round',
  'sheet_back': 'Back',
  'sheet_cancel': 'Cancel',
  'sheet_win': 'Win',
  'sheet_hand': 'Hand',
  'sheet_rummy': 'Rummy',
  'sheet_sign': 'Plus or minus',
  'sheet_delete': 'Delete',
  'sheet_total': 'Total {before} → {after}',
  'sheet_was': 'Was {score}',
  'sheet_players': 'Players',
  'sheet_players_hint': 'New players join with 0 points for earlier rounds.',
  'sheet_players_min':
      'A game needs at least 2 players, so nobody can be removed now.',
  'sheet_remove': 'Remove',
  'sheet_remove_title': 'Remove {name}?',
  'sheet_remove_message':
      'Their column and all their scores will be deleted from this game.',
  'sheet_add_player': 'Add player',
  'sheet_new_name': 'New player name',
  'sheet_add': 'Add',
  'sheet_done': 'Done',
  'sheet_discard_title': 'Discard round {n}?',
  'sheet_discard_message': 'The scores typed for this round will be lost.',
  'sheet_discard': 'Discard round',
  'sheet_keep_writing': 'Keep writing',
  'sheet_exit_title': 'Leave this game?',
  'sheet_exit_message': 'All rounds in this game will be lost.',
  'sheet_exit': 'Leave game',
  'sheet_keep_playing': 'Keep playing',
  'sheet_finish_title': 'Finish the game?',
  'sheet_finish_one':
      '{names} wins with {score} points and gets one career win.',
  'sheet_finish_shared':
      '{names} share the win with {score} points. Each gets one career win.',
  'sheet_and': 'and',
  'sheet_finish_game': 'Finish game',
  'sheet_retry': 'Try again',
  'invalid_score': 'Enter a whole number from -2147483648 to 2147483647.',
  'score_total_overflow':
      'This score would exceed the supported total. Enter a smaller value.',
  'finish_save_failed': 'Could not save the result. Retry to finish the game.',

  // Win Screen
  'winner': 'WINNER',
  'winners': 'WINNERS',
  'play_again': 'PLAY AGAIN',
  'score_progress': 'SCORE PROGRESS',
  'round': 'ROUND',
  'return_home': 'RETURN HOME',

  // Team Credits
  'project_lead': 'PROJECT LEAD',
  'close': 'CLOSE',

  // How to Play
  'rules_title': 'HOW TO PLAY',
  'rules_content':
      '1. Getting Started\n\n'
      'Add players in the Players section, or tap a card there to change the name or delete the player. You need at least 2 players to start a game.\n\n'
      '2. Starting a Game\n\n'
      'Tap "Play", then tap the cards of at least 2 players to turn them over. "New player" adds someone to the list. Tap the "Start" button to begin tracking scores.\n\n'
      '3. Scoring System\n\n'
      'Points are tracked in rounds. Lower scores are better - the player with the lowest total score wins!\n\n'
      'Scoring Values:\n'
      '- Regular Win: -40 points\n'
      '- Going Out (Hand): -140 points\n'
      '- Rummy Win: -500 points\n\n'
      'You can also type any other positive or negative score on the keypad.\n\n'
      '4. Adding Rounds\n\n'
      'Tap "Write round" or the empty line under the last round. Players are scored from left to right: tap Win, Hand or Rummy for the winner and type the points for everyone else (+/− switches the sign). "Next" moves to the next player and "Save round" finishes the round. Tap any box in the round to jump to it.\n\n'
      '5. Tracking Progress\n\n'
      'Every player has a column with their place and total on top, and every round is one line. The yellow column is in the lead (lowest total); equal totals share a place (1st, 1st, 3rd). Tap any past score to correct it.\n\n'
      '6. Finishing the Game\n\n'
      'When ready, tap "Finish". Every player with the lowest total score shares the win and receives one full career win in the Ranking section, which also keeps every finished game with its score sheet.\n\n'
      '7. Adding and Removing Players\n\n'
      'Tap the player button in the top right corner to add or remove players during a game. At least 2 players must remain in the game.\n\n'
      '8. Game State\n\n'
      'Your game progress is automatically saved. If you exit and return, you can resume from where you left off by tapping "Continue round" in the menu.',
};
