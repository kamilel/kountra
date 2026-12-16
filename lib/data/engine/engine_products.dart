part of 'calculation_engine.dart';

/// Admin screens: products and their rates.
mixin _ProductsEngine on _EngineBase {
  // =====================================================================
  // Admin: products
  // =====================================================================

  @override
  Future<List<ProductRow>> adminProducts() => _respond(() {
        final now = DateTime.now();
        final rows = [
          for (final p in _data.products)
            ProductRow(
              product: p,
              openJobCount: _data.jobs.where((j) => j.isOpen && j.items.any((i) => i.productId == p.id)).length,
              unitsThisMonth: sumUnits(
                _data.entries.where((e) => e.productId == p.id && isSameMonth(e.workDate, now)),
              ),
            ),
        ]..sort((a, b) => a.product.name.compareTo(b.product.name));
        return rows;
      });

  @override
  Future<ProductDetail?> productDetail(String productId) => _respond<ProductDetail?>(() {
        final product = _productOrNull(productId);
        if (product == null) return null;
        final now = DateTime.now();
        final entries = _data.entries.where((e) => e.productId == productId).toList();
        final thisMonth = entries.where((e) => isSameMonth(e.workDate, now));
        final jobs = _data.jobs.where((j) => j.items.any((i) => i.productId == productId)).toList()
          ..sort((a, b) {
            if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
            return a.deadline.compareTo(b.deadline);
          });

        return ProductDetail(
          product: product,
          rateHistory: (_data.rateHistory[productId] ?? const <RateChange>[]).reversed.toList(),
          jobs: [
            for (final job in jobs)
              ProductJobRow(
                jobId: job.id,
                jobName: job.name,
                status: job.status,
                produced: sumUnits(entries.where((e) => e.jobId == job.id)),
                target: job.items.firstWhere((i) => i.productId == productId).target,
              ),
          ],
          unitsThisMonth: sumUnits(thisMonth),
          paidThisMonthCents: sumAmountCents(thisMonth),
          unitsAllTime: sumUnits(entries),
          paidAllTimeCents: sumAmountCents(entries),
        );
      });

  void _checkProduct(String name, int rateCents, {String? exceptId}) {
    final nameError = validateName(name);
    if (nameError != null) throw RuleException(nameError);
    final rateError = validateRate(rateCents);
    if (rateError != null) throw RuleException(rateError);
    final taken = _data.products.any(
      (p) => p.id != exceptId && p.name.trim().toLowerCase() == name.trim().toLowerCase(),
    );
    if (taken) throw const RuleException(RuleViolation.nameTaken);
  }

  @override
  Future<String> createProduct({required String name, required int rateCents}) => _respond(() {
        _checkProduct(name, rateCents);
        final product = Product(id: newId(), name: name.trim(), rateCents: rateCents);
        _data.products.add(product);
        _data.rateHistory[product.id] = [RateChange(rateCents: rateCents, from: dateOnly(DateTime.now()))];
        notifyListeners();
        return product.id;
      });

  @override
  Future<void> updateProduct(String productId, {required String name, required int rateCents}) =>
      _respond(() {
        final product = _productOrNull(productId);
        if (product == null) throw const RuleException(RuleViolation.notFound);
        _checkProduct(name, rateCents, exceptId: productId);

        if (rateCents != product.rateCents) {
          final history = _data.rateHistory.putIfAbsent(productId, () => []);
          final today = dateOnly(DateTime.now());
          history.removeWhere((c) => isSameDay(c.from, today)); // several changes on one day: keep the last
          history.add(RateChange(rateCents: rateCents, from: today));
        }
        _replace(_data.products, (p) => p.id == productId, product.copyWith(name: name.trim(), rateCents: rateCents));
        notifyListeners();
      });

  @override
  Future<void> setProductArchived(String productId, {required bool archived}) => _respond(() {
        final product = _productOrNull(productId);
        if (product == null) throw const RuleException(RuleViolation.notFound);
        _replace(_data.products, (p) => p.id == productId, product.copyWith(archived: archived));
        notifyListeners();
      });
}
