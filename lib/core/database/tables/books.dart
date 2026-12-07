import 'package:drift/drift.dart';

@DataClassName('Book')
class Books extends Table {
  TextColumn get id => text()();

  TextColumn get title => text()();

  TextColumn get author =>
      text().withDefault(const Constant('Unknown author'))();

  TextColumn get description => text().nullable()();

  TextColumn get language => text().nullable()();

  TextColumn get publisher => text().nullable()();

  TextColumn get filePath => text()();

  TextColumn get coverPath => text().nullable()();

  TextColumn get fileHash => text().unique()();

  IntColumn get fileSize => integer().withDefault(const Constant(0))();

  IntColumn get chapterCount => integer().withDefault(const Constant(0))();

  RealColumn get progress => real().withDefault(const Constant(0.0))();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  BoolColumn get isFinished => boolean().withDefault(const Constant(false))();

  DateTimeColumn get importedAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get lastOpenedAt => dateTime().nullable()();

  DateTimeColumn get finishedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
