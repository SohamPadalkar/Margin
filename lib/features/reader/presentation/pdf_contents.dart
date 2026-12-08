import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/open_reading_book.dart';
import '../data/pdf_reflow.dart';

final _chaptersProvider = FutureProvider.autoDispose
    .family<List<PdfChapter>, (String, int)>(
      (ref, request) =>
          readPdfChapters(request.$1, request.$2, isActive: () => ref.mounted),
    );

class PdfContents extends ConsumerWidget {
  const PdfContents({
    super.key,
    required this.path,
    required this.pageCount,
    required this.currentPage,
  });

  final String path;
  final int pageCount;
  final int currentPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chapters = ref.watch(_chaptersProvider((path, pageCount)));
    return SafeArea(
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Chapters'),
                Tab(text: 'Pages'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  chapters.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Finding chapter headings',
                      ),
                    ),
                    error: (_, _) => const Center(
                      child: Text('Chapter headings could not be loaded.'),
                    ),
                    data: (items) => items.isEmpty
                        ? const Center(
                            child: Text('No chapter headings found.'),
                          )
                        : ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final chapter = items[index];
                              return ListTile(
                                contentPadding: EdgeInsetsDirectional.only(
                                  start: chapter.isSubsection ? 36 : 16,
                                  end: 16,
                                ),
                                title: Text(
                                  chapter.label,
                                  style: chapter.isSubsection
                                      ? Theme.of(context).textTheme.bodyMedium
                                      : null,
                                ),
                                subtitle: Text('Page ${chapter.page + 1}'),
                                selected: chapter.page == currentPage,
                                onTap: () => Navigator.pop(context, chapter),
                              );
                            },
                          ),
                  ),
                  ListView.builder(
                    itemCount: pageCount,
                    itemBuilder: (context, page) => ListTile(
                      title: Text('Page ${page + 1}'),
                      selected: currentPage == page,
                      onTap: () => Navigator.pop(context, page),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
