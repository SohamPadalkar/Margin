enum MarginTheme {
  paper,
  dusk,
  midnight;

  String get label => switch (this) {
    MarginTheme.paper => 'Paper',
    MarginTheme.dusk => 'Dusk',
    MarginTheme.midnight => 'Midnight',
  };

  String get description => switch (this) {
    MarginTheme.paper => 'Like a physical book',
    MarginTheme.dusk => 'Soft and comfortable darkness',
    MarginTheme.midnight => 'Pure black, fewer distractions',
  };
}
