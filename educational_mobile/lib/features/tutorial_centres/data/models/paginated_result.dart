class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedResult.fromJson(Map<String, dynamic> json, List<T> items) {
    return PaginatedResult<T>(
      items: items,
      currentPage: (json['current_page'] as num? ?? 1).toInt(),
      lastPage: (json['last_page'] as num? ?? 1).toInt(),
      perPage: (json['per_page'] as num? ?? items.length).toInt(),
      total: (json['total'] as num? ?? items.length).toInt(),
    );
  }
}
