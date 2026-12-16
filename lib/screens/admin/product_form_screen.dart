import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/page.dart';

/// Create a product (no [productId]) or edit its name and rate.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.productId});

  final String? productId;

  bool get isEdit => productId != null;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  late final AppServices _services;
  late final AsyncController<ProductDetail?> _controller;
  final _name = TextEditingController();
  final _rate = TextEditingController();
  bool _initialised = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    final id = widget.productId;
    _controller = AsyncController(
      fetch: () async => id == null ? null : await _services.repository.productDetail(id),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _initFrom(ProductDetail? detail) {
    if (_initialised) return;
    _initialised = true;
    if (detail != null) {
      _name.text = detail.product.name;
      _rate.text = centsToInput(detail.product.rateCents);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    final s = AppStrings.of(context);
    final router = GoRouter.of(context);
    final tab = Routes.tabRoot(GoRouterState.of(context).matchedLocation);
    final messenger = ScaffoldMessenger.of(context);

    final cents = parseEuroToCents(_rate.text);
    final rateError = validateRate(cents);
    if (rateError != null) {
      setState(() => _error = s.violation(rateError));
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.isEdit) {
        await _services.repository.updateProduct(widget.productId!, name: _name.text, rateCents: cents!);
        router.pop();
      } else {
        final id = await _services.repository.createProduct(name: _name.text, rateCents: cents!);
        router.pushReplacement(Routes.product(tab, id)); // the form is replaced by the new product
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.saved), duration: const Duration(seconds: 3)));
    } on RuleException catch (e) {
      if (mounted) setState(() => _error = s.violation(e.violation));
    } catch (_) {
      if (mounted) setState(() => _error = s.violation(RuleViolation.unknown));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      body: AsyncView<ProductDetail?>(
        controller: _controller,
        builder: (context, detail) {
          _initFrom(detail);
          if (widget.isEdit && detail == null) return Center(child: Text(s.notFound));
          return DetailScroll(
            children: [
              Text(widget.isEdit ? s.editProduct : s.newProduct, style: AppText.headline.copyWith(fontSize: 24)),
              gap,
              TextField(
                controller: _name,
                maxLength: maxNameLength,
                textInputAction: TextInputAction.next,
                decoration: AppTheme.input(label: s.name, icon: Icons.inventory_2_outlined),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: AppTheme.input(label: s.rateEuro, icon: Icons.euro).copyWith(hintText: '0.12'),
                onSubmitted: (_) => _busy ? null : _save(),
              ),
              if (widget.isEdit) ...[
                const SizedBox(height: 8),
                Text(s.rateChangeNote, style: AppText.small),
              ],
              const SizedBox(height: 24),
              if (_error != null) ...[
                Text(_error!, style: AppText.body.copyWith(color: AppColors.danger)),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(widget.isEdit ? s.saveChanges : s.createProduct),
              ),
            ],
          );
        },
      ),
    );
  }
}
