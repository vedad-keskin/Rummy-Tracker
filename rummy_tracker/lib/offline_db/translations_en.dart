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
  'play_now': 'PLAY NOW',
  'players': 'PLAYERS',
  'ranking': 'RANKING',
  'about_app': 'About Rummy Tracker',
  'background': 'BACKGROUND',
  'change_background': 'Next background',
  'background_game_night': 'Game Night',
  'background_burgundy_club': 'Burgundy Club',
  'background_emerald_felt': 'Emerald Felt',
  'background_modern_midnight': 'Modern Midnight',

  // Player Selection Screen
  'select_players': 'SELECT PLAYERS',
  'selected_min_2': 'SELECTED (MIN. 2)',
  'no_players_found': 'NO PLAYERS FOUND',
  'wins': 'WINS',
  'start_game': 'START GAME',

  // Players Screen
  'enter_name': 'Enter Name',
  'edit_name': 'EDIT NAME',
  'enter_new_name': 'ENTER NEW NAME',
  'cancel': 'CANCEL',
  'save': 'SAVE',
  'next': 'NEXT',
  'back': 'BACK',
  'player_already_exists': 'Player already exists!',

  // Ranking Screen
  'reset_wins': 'RESET WINS?',
  'reset_wins_warning':
      'This will clear all player win records. This action cannot be undone.',
  'reset': 'RESET',

  // Tracking Screen
  'points_tracker': 'POINTS TRACKER',
  'invalid_score': 'Enter a whole number from -2147483648 to 2147483647.',
  'score_total_overflow':
      'This score would exceed the supported total. Enter a smaller value.',
  'no_rounds': 'Ready to score',
  'no_rounds_hint': 'Add a round below to record your first scores.',
  'add_round': 'ADD ROUND',
  'finish': 'FINISH',
  'add_point': 'ADD POINT',
  'complete': 'COMPLETE',
  'exit_game': 'EXIT GAME?',
  'exit_game_warning':
      'You have rounds in progress. Are you sure you want to exit? All progress will be lost.',
  'exit': 'EXIT',
  'finish_game': 'FINISH GAME?',
  'finish_game_confirm':
      'Finish the game? Every player tied for the lowest total receives one career win.',
  'finish_save_failed': 'Could not save the result. Retry to finish the game.',
  'retry': 'RETRY',
  'remove_player': 'REMOVE PLAYER?',
  'remove_player_confirm': 'from the game? This action cannot be undone.',
  'remove': 'REMOVE',
  'minimum_players_required': 'Minimum 2 players required',
  'player_removed': 'removed',
  'add_player': 'ADD PLAYER',
  'add_new_player': 'ADD NEW PLAYER',
  'select_existing_player': 'SELECT EXISTING',
  'no_available_players': 'All players are already in the session',
  'player_added': 'added to session',
  'edit_score': 'EDIT SCORE',
  'score_updated': 'Score updated',
  'or_divider': 'OR',
  'create_new': 'CREATE NEW',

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

  // Common
  'rummy': 'RUMMY',

  // How to Play
  'how_to_play': 'HOW TO PLAY',
  'rules_title': 'HOW TO PLAY',
  'rules_content':
      '1. Getting Started\n\n'
      'Add players in the Players section. You need at least 2 players to start a game.\n\n'
      '2. Starting a Game\n\n'
      'Tap "PLAY NOW" and select at least 2 players. Tap "START GAME" to begin tracking scores.\n\n'
      '3. Scoring System\n\n'
      'Points are tracked in rounds. Lower scores are better - the player with the lowest total score wins!\n\n'
      'Scoring Values:\n'
      '- Regular Win: -40 points\n'
      '- Going Out (Hand): -140 points\n'
      '- Rummy Win: -500 points\n\n'
      'You can also add custom positive or negative scores using the input field.\n\n'
      '4. Adding Rounds\n\n'
      'Tap "ADD ROUND" to start entering scores for a new round. Select each player and enter their score using preset buttons or the custom input field. Tap "ADD POINT" to move to the next player, or "COMPLETE" when finished with all players.\n\n'
      '5. Tracking Progress\n\n'
      'Players are sorted live by their total score (lowest first), including scores being entered. Equal totals share a rank (1st, 1st, 3rd). The score-entry sequence stays fixed for the round. The current round is highlighted in teal. Completed rounds appear as columns on the right.\n\n'
      '6. Finishing the Game\n\n'
      'When ready, tap "FINISH". Every player with the lowest total score shares the win and receives one full career win in the Rankings section.\n\n'
      '7. Removing Players\n\n'
      'You can remove players during a game by tapping the X button next to their name. At least 2 players must remain in the game.\n\n'
      '8. Game State\n\n'
      'Your game progress is automatically saved. If you exit and return, you can resume from where you left off by tapping "PLAY NOW" again.',
};
